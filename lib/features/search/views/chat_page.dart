import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:glassmorphism/glassmorphism.dart';

import 'package:animate_do/animate_do.dart';
import 'package:search_engine/core/theme/app_theme.dart';
import 'package:search_engine/features/search/controllers/search_controller.dart';
import 'package:search_engine/features/search/models/search_model.dart';
import 'package:search_engine/features/search/providers/models_provider.dart';
import 'package:search_engine/features/history/providers/sessions_provider.dart';
import 'package:search_engine/features/auth/controllers/auth_controller.dart';
import 'package:search_engine/core/widgets/app_drawer.dart';
import 'package:search_engine/core/widgets/create_group_dialog.dart';
import 'package:search_engine/core/widgets/typing_indicator_widget.dart';
import 'dart:async';
import 'package:search_engine/core/services/socket_lifecycle_manager.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isModelSelectorOpen = false;
  Timer? _typingDebounceTimer;
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    // Scroll to bottom when messages update
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
      // Initialize lifecycle manager with socket service
      _initializeLifecycleManager();
    });
  }

  void _initializeLifecycleManager() {
    final socketService = ref.read(socketServiceProvider);
    final lifecycleManager = SocketLifecycleManager();
    lifecycleManager.initialize(socketService);

    // Check if we're in a group chat session and register it
    final currentSessionId = ref.read(currentConversationIdProvider);
    final sessionsState = ref.read(sessionsProvider);

    if (currentSessionId != null) {
      final session = sessionsState.sessions
          .where((s) => s.sessionId == currentSessionId)
          .firstOrNull;
      final isGroup = session != null && session.participantsCount > 0;
      lifecycleManager.onEnterSession(currentSessionId, isGroup: isGroup);
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void deactivate() {
    // Check if we should leave the session (only for non-group chats)
    final lifecycleManager = SocketLifecycleManager();

    // Only disconnect for non-group chats
    // Group chats maintain socket connection for real-time updates
    if (!lifecycleManager.isGroupChatActive) {
      lifecycleManager.onLeaveSession();
    }
    super.deactivate();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _typingDebounceTimer?.cancel();
    // Stop typing when leaving the screen
    _stopTyping();
    super.dispose();
  }

  /// Emit typing started event for group chats
  void _startTyping() {
    if (_isTyping) return;

    final currentSessionId = ref.read(currentConversationIdProvider);
    final sessionsState = ref.read(sessionsProvider);

    // Only emit for group chats
    if (currentSessionId != null) {
      final session = sessionsState.sessions
          .where((s) => s.sessionId == currentSessionId)
          .firstOrNull;
      if (session != null && session.participantsCount > 0) {
        final authState = ref.read(authControllerProvider);
        final socketService = ref.read(socketServiceProvider);

        socketService.emitTypingStarted(
          currentSessionId,
          userId: authState.user?.id,
          userName: authState.user?.name ?? 'User',
          userAvatar: authState.user?.photoUrl,
        );
        _isTyping = true;
      }
    }
  }

  /// Format timestamp to HH:mm format
  String _formatTime(DateTime timestamp) {
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// Emit typing stopped event for group chats
  void _stopTyping() {
    if (!_isTyping) return;

    final currentSessionId = ref.read(currentConversationIdProvider);
    final authState = ref.read(authControllerProvider);
    final socketService = ref.read(socketServiceProvider);

    if (currentSessionId != null) {
      socketService.emitTypingStopped(
        currentSessionId,
        userId: authState.user?.id,
      );
      _isTyping = false;
    }
  }

  /// Handle text input changes with debounce for typing events
  void _onTextChanged(String value) {
    _typingDebounceTimer?.cancel();

    if (value.isNotEmpty) {
      _startTyping();
      // Stop typing after 2 seconds of inactivity
      _typingDebounceTimer = Timer(const Duration(seconds: 2), () {
        _stopTyping();
      });
    } else {
      _stopTyping();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedModels = ref.watch(selectedModelsProvider);
    final chatState = ref.watch(searchControllerProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      drawer: const AppDrawer(),
      appBar: _buildFuturisticAppBar(selectedModels),
      body: Stack(
        children: [
          // 1. Deep Background Gradient
          Container(
            decoration: BoxDecoration(
              gradient: isDark ? AppTheme.darkGradient : AppTheme.lightGradient,
            ),
          ),

          // 2. Animated Blobs - Right
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primaryColor.withOpacity(0.2),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withOpacity(0.2),
                    blurRadius: 100,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),

          // 2b. Animated Blobs - Left
          Positioned(
            top: -80,
            left: -100,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.secondaryColor.withOpacity(0.15),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.secondaryColor.withOpacity(0.15),
                    blurRadius: 80,
                    spreadRadius: 40,
                  ),
                ],
              ),
            ),
          ),

          // 3. Glass Overlay
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
            child: Container(
              color: isDark
                  ? Colors.black.withOpacity(0.1)
                  : Colors.white.withOpacity(0.1),
            ),
          ),

          // 4. Content
          Column(
            children: [
              Expanded(
                child: chatState.when(
                  data: (messages) {
                    if (messages.isEmpty) {
                      return _buildEmptyState();
                    }
                    // Scroll to bottom after messages load
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _scrollToBottom();
                    });
                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 120, 16, 20),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        return _buildMessageItem(messages[index]);
                      },
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, stack) => Center(child: Text('Error: $err')),
                ),
              ),
              _buildFuturisticInputArea(selectedModels),
            ],
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildFuturisticAppBar(List<SearchModel> selectedModels) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: Builder(
        builder: (context) => IconButton(
          icon: Icon(Icons.menu, color: isDark ? Colors.white : Colors.black87),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
      flexibleSpace: GlassmorphicContainer(
        width: double.infinity,
        height: double.infinity,
        borderRadius: 0,
        blur: 20,
        alignment: Alignment.bottomCenter,
        border: 0,
        linearGradient: LinearGradient(
          colors: isDark
              ? [
                  AppTheme.darkBackground.withOpacity(0.8),
                  AppTheme.darkBackground.withOpacity(0.6),
                ]
              : [Colors.white.withOpacity(0.8), Colors.white.withOpacity(0.6)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderGradient: LinearGradient(
          colors: [
            Colors.white.withOpacity(0.1),
            Colors.white.withOpacity(0.05),
          ],
        ),
        child: Container(),
      ),
      title: Text(
        'Ask-Ape',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      centerTitle: true,
      actions: [
        // Group button - only show for authenticated users and non-group sessions
        Builder(
          builder: (context) {
            final authState = ref.watch(authControllerProvider);
            final currentSessionId = ref.watch(currentConversationIdProvider);
            final sessionsState = ref.watch(sessionsProvider);

            // Check if current session is already a group
            bool isAlreadyGroup = false;
            if (currentSessionId != null) {
              final session = sessionsState.sessions
                  .where((s) => s.sessionId == currentSessionId)
                  .firstOrNull;
              isAlreadyGroup = session != null && session.participantsCount > 0;
            }

            // Only show group icon if authenticated and not already a group
            if (authState.isLoggedIn && !isAlreadyGroup) {
              return IconButton(
                icon: Icon(
                  Icons.groups_rounded,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                tooltip: currentSessionId == null
                    ? 'Create Group'
                    : 'Convert to Group',
                onPressed: _handleGroupTap,
              );
            }
            return const SizedBox.shrink();
          },
        ),
        IconButton(
          icon: Icon(Icons.add, color: isDark ? Colors.white : Colors.black87),
          onPressed: () {
            ref.read(searchControllerProvider.notifier).startNewChat();
          },
          tooltip: 'New Chat',
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  /// Handle group icon tap - smart behavior based on current state
  void _handleGroupTap() {
    final currentSessionId = ref.read(currentConversationIdProvider);
    final authState = ref.read(authControllerProvider);

    // Check if user is authenticated
    if (!authState.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in to create or join groups'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (currentSessionId == null) {
      // Empty chat - Create new group
      CreateGroupDialog.show(
        context,
        existingSessionId: null,
        onGroupCreated: (sessionId) {
          // Mark as group and navigate
          ref.read(sessionsProvider.notifier).convertToGroup(sessionId);
          ref
              .read(searchControllerProvider.notifier)
              .loadConversation(sessionId);
        },
      );
    } else {
      // Existing chat - Convert to group
      CreateGroupDialog.show(
        context,
        existingSessionId: currentSessionId,
        onGroupCreated: (sessionId) {
          ref.read(sessionsProvider.notifier).convertToGroup(sessionId);
        },
      );
    }
  }

  void _showModelSelector(BuildContext context) {
    setState(() => _isModelSelectorOpen = true);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final selectedModels = ref.watch(selectedModelsProvider);
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final selectedCount = selectedModels.length;

          return Container(
            height: MediaQuery.of(context).size.height * 0.65,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: Column(
              children: [
                // Handle bar
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppTheme.primaryColor.withOpacity(0.2),
                              AppTheme.secondaryColor.withOpacity(0.2),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.auto_awesome,
                          color: AppTheme.primaryColor,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select AI Models',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                            Text(
                              'Choose models to get parallel responses',
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.white54 : Colors.black45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$selectedCount selected',
                          style: const TextStyle(
                            color: AppTheme.primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1),

                // Models list
                Expanded(
                  child: ref
                      .watch(availableModelsProvider)
                      .when(
                        data: (models) => ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          itemCount: models.length,
                          itemBuilder: (context, index) {
                            final model = models[index];
                            final isSelected = selectedModels.any(
                              (m) => m.id == model.id,
                            );

                            // Provider-based colors
                            Color providerColor = AppTheme.primaryColor;
                            IconData providerIcon = Icons.smart_toy;
                            if (model.provider.toLowerCase().contains(
                              'deepseek',
                            )) {
                              providerColor = const Color(0xFF00D4AA);
                              providerIcon = Icons.auto_awesome;
                            } else if (model.provider.toLowerCase().contains(
                                  'meta',
                                ) ||
                                model.provider.toLowerCase().contains(
                                  'llama',
                                )) {
                              providerColor = const Color(0xFF0668E1);
                              providerIcon = Icons.psychology;
                            } else if (model.provider.toLowerCase().contains(
                              'qwen',
                            )) {
                              providerColor = const Color(0xFF7C3AED);
                              providerIcon = Icons.memory;
                            } else if (model.provider.toLowerCase().contains(
                              'mistral',
                            )) {
                              providerColor = const Color(0xFFFF6B35);
                              providerIcon = Icons.air;
                            }

                            return GestureDetector(
                              onTap: () {
                                ref
                                    .read(selectedModelsProvider.notifier)
                                    .toggleModel(model);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? providerColor.withOpacity(0.1)
                                      : (isDark
                                            ? Colors.white.withOpacity(0.05)
                                            : Colors.grey.withOpacity(0.05)),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? providerColor
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    // Provider icon
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: providerColor.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        providerIcon,
                                        color: providerColor,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 14),

                                    // Model info
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  model.displayName.isNotEmpty
                                                      ? model.displayName
                                                      : model.name,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                    color: isDark
                                                        ? Colors.white
                                                        : Colors.black87,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (model.isDefault) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.accentColor
                                                        .withOpacity(0.2),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                  child: const Text(
                                                    'DEFAULT',
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color:
                                                          AppTheme.accentColor,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            model.provider,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: providerColor,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          if (model.description.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              model.description,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: isDark
                                                    ? Colors.white38
                                                    : Colors.black38,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),

                                    // Checkbox
                                    AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? providerColor
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: isSelected
                                              ? providerColor
                                              : (isDark
                                                    ? Colors.white24
                                                    : Colors.black12),
                                          width: 2,
                                        ),
                                      ),
                                      child: isSelected
                                          ? const Icon(
                                              Icons.check,
                                              color: Colors.white,
                                              size: 16,
                                            )
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        loading: () => const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(
                                color: AppTheme.primaryColor,
                              ),
                              SizedBox(height: 16),
                              Text('Loading models...'),
                            ],
                          ),
                        ),
                        error: (error, _) => Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: Colors.redAccent,
                                size: 48,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Failed to load models',
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white70
                                      : Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                onPressed: () {
                                  ref
                                      .read(availableModelsProvider.notifier)
                                      .refresh();
                                },
                                icon: const Icon(Icons.refresh),
                                label: const Text('Retry'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryColor,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ),

                // Bottom button
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                    border: Border(
                      top: BorderSide(
                        color: isDark
                            ? Colors.white10
                            : Colors.black.withOpacity(0.05),
                      ),
                    ),
                  ),
                  child: SafeArea(
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: selectedCount > 0
                            ? () {
                                Navigator.pop(context);
                                setState(() => _isModelSelectorOpen = false);
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          disabledBackgroundColor: isDark
                              ? Colors.white10
                              : Colors.grey.shade200,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          selectedCount > 0
                              ? 'Done ($selectedCount models)'
                              : 'Select at least 1 model',
                          style: TextStyle(
                            color: selectedCount > 0
                                ? Colors.white
                                : (isDark ? Colors.white38 : Colors.black38),
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ).whenComplete(() {
      setState(() => _isModelSelectorOpen = false);
    });
  }

  Widget _buildMessageItem(ChatMessage message) {
    if (message.isUser) {
      // Check if this is a message from another user in a group chat
      final bool hasGroupSender = message.senderName != null;

      // Check if current session is a group chat (for current user's messages)
      final currentSessionId = ref.read(currentConversationIdProvider);
      final sessionsState = ref.read(sessionsProvider);
      final currentSession = sessionsState.sessions
          .where((s) => s.sessionId == currentSessionId)
          .firstOrNull;
      final isGroupChat =
          currentSession != null && currentSession.participantsCount > 1;

      // Get current user info for their own messages in group chat
      final authState = ref.read(authControllerProvider);
      final currentUserName = authState.user?.name ?? 'You';
      final currentUserInitial = currentUserName.isNotEmpty
          ? currentUserName[0].toUpperCase()
          : 'U';

      if (hasGroupSender || isGroupChat) {
        // Group chat message - show avatar outside container
        final displayName = hasGroupSender
            ? message.senderName!
            : currentUserName;
        final displayInitial = hasGroupSender
            ? (message.senderAvatar ?? message.senderName![0].toUpperCase())
            : currentUserInitial;

        return Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(bottom: 20),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Message container with name and text
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFF6366F1)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(4),
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7C3AED).withOpacity(0.35),
                          blurRadius: 16,
                          offset: const Offset(4, 6),
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Sender name at top
                        Text(
                          displayName,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color.fromARGB(255, 255, 255, 255),
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Message text
                        Text(
                          message.text,
                          style: const TextStyle(
                            color: Color.fromARGB(255, 234, 234, 234),
                            fontSize: 15,
                            height: 1.4,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Avatar outside container on the right with concentric circle border
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF7C3AED),
                      width: 2,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.white,
                    child: Text(
                      displayInitial,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      // Solo chat message (current user) - no avatar
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 20),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.8,
          ),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7C3AED), Color(0xFF6366F1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(4),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withOpacity(0.35),
                blurRadius: 16,
                offset: const Offset(4, 6),
                spreadRadius: 1,
              ),
            ],
          ),
          child: Text(
            message.text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    } else {
      // AI Response(s)
      return Container(
        margin: const EdgeInsets.only(bottom: 32),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.92,
        ),
        child: message.aiResponses.isEmpty
            ? _buildThinkingAnimation(
                Theme.of(context).brightness == Brightness.dark,
              )
            : message.aiResponses.length > 1
            ? _buildTabbedResponses(message.aiResponses)
            : _buildAiResponseCard(message.aiResponses.first, false),
      );
    }
  }

  /// Tabbed view for multiple AI model responses - better UX than horizontal scroll
  /// Beautiful tabbed responses with pill-style model selector
  Widget _buildTabbedResponses(List<AiResponse> responses) {
    return _ModelTabsWidget(
      responses: responses,
      getModelColor: _getModelColor,
      buildThinkingAnimation: _buildThinkingAnimation,
    );
  }

  /// Get color based on model/provider name
  Color _getModelColor(String modelName) {
    final name = modelName.toLowerCase();
    if (name.contains('deepseek')) return const Color(0xFF00BCD4);
    if (name.contains('llama') || name.contains('meta'))
      return const Color(0xFF1976D2);
    if (name.contains('qwen')) return const Color(0xFF9C27B0);
    if (name.contains('mistral')) return const Color(0xFFFF5722);
    if (name.contains('gpt') || name.contains('openai'))
      return const Color(0xFF10A37F);
    if (name.contains('claude') || name.contains('anthropic'))
      return const Color(0xFFD97706);
    if (name.contains('gemini') || name.contains('google'))
      return const Color(0xFF4285F4);
    return AppTheme.primaryColor;
  }

  Widget _buildAiResponseCard(AiResponse response, bool isMulti) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E1E2E).withOpacity(
                0.6,
              ) // Darker, sleeker background
            : Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isMulti
              ? AppTheme.secondaryColor.withOpacity(0.5)
              : Colors.white.withOpacity(0.1),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.3)
                : Colors.grey.withOpacity(0.15),
            blurRadius: 20,
            spreadRadius: 2,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withOpacity(0.05)
                      : Colors.black.withOpacity(0.05),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.secondaryColor.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.smart_toy,
                        size: 14,
                        color: AppTheme.secondaryColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      response.modelName,
                      style: const TextStyle(
                        color: AppTheme.secondaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(
                        Icons.copy,
                        size: 16,
                        color: isDark ? Colors.white38 : Colors.black38,
                      ),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: response.content),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Copied to clipboard')),
                        );
                      },
                      tooltip: 'Copy',
                    ),
                  ],
                ),
              ),

              // Content
              Padding(
                padding: const EdgeInsets.all(16),
                child: response.content.isEmpty
                    ? _buildThinkingAnimation(isDark)
                    : response.content.startsWith('⚠️')
                    ? _buildErrorContent(response.content, isDark)
                    : MarkdownBody(
                        data: response.content,
                        styleSheet: MarkdownStyleSheet(
                          p: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 15,
                            height: 1.6,
                          ),
                          code: TextStyle(
                            backgroundColor: isDark
                                ? Colors.black.withOpacity(0.3)
                                : Colors.grey.withOpacity(0.1),
                            color: AppTheme.accentColor,
                            fontFamily: 'monospace',
                          ),
                          codeblockDecoration: BoxDecoration(
                            color: isDark
                                ? Colors.black.withOpacity(0.3)
                                : Colors.grey.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Beautiful AI thinking animation with dynamic text
  Widget _buildThinkingAnimation(bool isDark) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      builder: (context, value, child) {
        return Opacity(opacity: value, child: child);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Thinking indicator row
          Row(
            children: [
              // Animated brain icon with pulse
              _ThinkingIcon(isDark: isDark),
              const SizedBox(width: 12),
              // Animated text with dots
              _ThinkingText(isDark: isDark),
            ],
          ),
          const SizedBox(height: 16),

          // Shimmer lines to represent loading content
          ...List.generate(
            3,
            (index) => Padding(
              padding: EdgeInsets.only(bottom: index < 2 ? 10 : 0),
              child: _ShimmerLine(
                width: index == 0 ? 0.95 : (index == 1 ? 0.75 : 0.4),
                delay: index * 150,
                isDark: isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Error content with distinct styling
  Widget _buildErrorContent(String content, bool isDark) {
    final errorMessage = content
        .replaceFirst('⚠️ ', '')
        .replaceFirst('Error: ', '');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(isDark ? 0.15 : 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: Colors.red.shade400,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              errorMessage,
              style: TextStyle(
                color: isDark ? Colors.red.shade300 : Colors.red.shade700,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFuturisticInputArea(List<SearchModel> selectedModels) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final typingUsers = ref.watch(typingUsersProvider);
    final currentSessionId = ref.watch(currentConversationIdProvider);
    final sessionsState = ref.watch(sessionsProvider);

    // Check if current session is a group chat
    bool isGroupChat = false;
    if (currentSessionId != null) {
      final session = sessionsState.sessions
          .where((s) => s.sessionId == currentSessionId)
          .firstOrNull;
      isGroupChat = session != null && session.participantsCount > 0;
    }

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Typing Indicator (only for group chats)
          if (isGroupChat && typingUsers.isNotEmpty)
            TypingIndicatorWidget(typingUsers: typingUsers, isDark: isDark),

          // Model Selector Pill
          GestureDetector(
            onTap: () => _showModelSelector(context),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.cardBackground.withOpacity(0.9)
                    : Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppTheme.primaryColor.withOpacity(0.3),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.smart_toy, size: 16, color: AppTheme.primaryColor),
                  const SizedBox(width: 8),
                  Text(
                    selectedModels.isEmpty
                        ? 'Select AI Models'
                        : 'Using ${selectedModels.length} Model${selectedModels.length > 1 ? 's' : ''}',
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.keyboard_arrow_down,
                    size: 16,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ],
              ),
            ),
          ),

          // Input Field
          GlassmorphicContainer(
            width: double.infinity,
            height: 60,
            borderRadius: 30,
            blur: 20,
            alignment: Alignment.center,
            border: 1,
            linearGradient: LinearGradient(
              colors: isDark
                  ? [
                      Colors.white.withOpacity(0.05),
                      Colors.white.withOpacity(0.02),
                    ]
                  : [
                      Colors.white.withOpacity(0.8),
                      Colors.white.withOpacity(0.6),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderGradient: LinearGradient(
              colors: isDark
                  ? [
                      Colors.white.withOpacity(0.2),
                      Colors.white.withOpacity(0.05),
                    ]
                  : [
                      Colors.black.withOpacity(0.1),
                      Colors.black.withOpacity(0.05),
                    ],
            ),
            child: Row(
              children: [
                const SizedBox(width: 20),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Ask anything...',
                      hintStyle: TextStyle(
                        color: isDark
                            ? Colors.white.withOpacity(0.3)
                            : Colors.black.withOpacity(0.4),
                      ),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      isDense: true,
                    ),
                    onChanged: _onTextChanged,
                    onSubmitted: (value) {
                      _stopTyping();
                      _handleSearch(value, selectedModels);
                    },
                  ),
                ),
                Container(
                  margin: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                    ),
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.arrow_upward,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () =>
                        _handleSearch(_searchController.text, selectedModels),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _handleSearch(String query, List<SearchModel> models) {
    if (query.isNotEmpty && models.isNotEmpty) {
      ref.read(searchControllerProvider.notifier).sendPrompt(query, models);
      _searchController.clear();
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } else if (models.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one model')),
      );
    }
  }

  Widget _buildEmptyState() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final suggestions = [
      'Explain quantum computing',
      'Write a Python script for web scraping',
      'Best practices for Flutter state management',
      'Compose a poem about AI',
    ];

    final chipColors = [
      const Color(0xFFE3F2FD), // Light Blue
      const Color(0xFFF3E5F5), // Light Purple
      const Color(0xFFE8F5E9), // Light Green
      const Color(0xFFFFF3E0), // Light Orange
    ];

    final darkChipColors = [
      const Color(0xFF1565C0).withOpacity(0.3), // Blue
      const Color(0xFF6A1B9A).withOpacity(0.3), // Purple
      const Color(0xFF2E7D32).withOpacity(0.3), // Green
      const Color(0xFFEF6C00).withOpacity(0.3), // Orange
    ];

    final textColors = [
      const Color(0xFF1565C0), // Blue
      const Color(0xFF6A1B9A), // Purple
      const Color(0xFF2E7D32), // Green
      const Color(0xFFEF6C00), // Orange
    ];

    final darkTextColors = [
      const Color(0xFF90CAF9), // Light Blue
      const Color(0xFFCE93D8), // Light Purple
      const Color(0xFFA5D6A7), // Light Green
      const Color(0xFFFFCC80), // Light Orange
    ];

    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FadeInDown(
              duration: const Duration(milliseconds: 600),
              child: Container(
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  color: isDark ? AppTheme.cardBackground : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.primaryColor.withOpacity(0.2),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.auto_awesome_mosaic,
                  size: 60,
                  color: AppTheme.secondaryColor,
                ),
              ),
            ),
            const SizedBox(height: 30),
            FadeInDown(
              duration: const Duration(milliseconds: 600),
              delay: const Duration(milliseconds: 200),
              child: Text(
                'Multi-Model Intelligence',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ),
            const SizedBox(height: 10),
            FadeInDown(
              duration: const Duration(milliseconds: 600),
              delay: const Duration(milliseconds: 300),
              child: Text(
                'Select multiple models, compare responses,and find the best answer.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: isDark ? Colors.white54 : Colors.black54,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 40),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: List.generate(suggestions.length, (index) {
                final suggestion = suggestions[index];
                final colorIndex = index % chipColors.length;
                final backgroundColor = isDark
                    ? darkChipColors[colorIndex]
                    : chipColors[colorIndex];
                final textColor = isDark
                    ? darkTextColors[colorIndex]
                    : textColors[colorIndex];

                return FadeInUp(
                  duration: const Duration(milliseconds: 500),
                  delay: Duration(milliseconds: 400 + (index * 100)),
                  child: ActionChip(
                    label: Text(suggestion),
                    onPressed: () {
                      // Get selected models or auto-select if empty
                      List<SearchModel> modelsToUse = ref.read(
                        selectedModelsProvider,
                      );

                      // If no models selected, auto-select from available models
                      if (modelsToUse.isEmpty) {
                        final modelsAsync = ref.read(availableModelsProvider);

                        if (modelsAsync.hasValue &&
                            modelsAsync.value!.isNotEmpty) {
                          final availableModels = modelsAsync.value!;
                          // Select first available model or defaults
                          final defaults = availableModels
                              .where((m) => m.isDefault)
                              .toList();
                          modelsToUse = defaults.isNotEmpty
                              ? defaults
                              : [availableModels.first];
                          // Update provider for future use
                          ref
                              .read(selectedModelsProvider.notifier)
                              .selectModels(modelsToUse);
                        }
                      }

                      // If still no models, show error
                      if (modelsToUse.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Please select at least one model first',
                            ),
                          ),
                        );
                        return;
                      }

                      // Send message with the models we have
                      _searchController.text = suggestion;
                      _handleSearch(suggestion, modelsToUse);
                    },
                    backgroundColor: backgroundColor,
                    labelStyle: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: textColor.withOpacity(0.3)),
                    ),
                    elevation: 0,
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// Animated pulsing brain/sparkle icon
class _ThinkingIcon extends StatefulWidget {
  final bool isDark;
  const _ThinkingIcon({required this.isDark});

  @override
  State<_ThinkingIcon> createState() => _ThinkingIconState();
}

class _ThinkingIconState extends State<_ThinkingIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(
      begin: 0.9,
      end: 1.1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _glowAnimation = Tween<double>(
      begin: 0.3,
      end: 0.8,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [
                AppTheme.primaryColor.withOpacity(_glowAnimation.value),
                AppTheme.secondaryColor.withOpacity(_glowAnimation.value * 0.8),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryColor.withOpacity(
                  _glowAnimation.value * 0.5,
                ),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Transform.scale(
            scale: _scaleAnimation.value,
            child: const Icon(
              Icons.auto_awesome,
              size: 18,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }
}

/// Animated thinking text with cycling messages and dots
class _ThinkingText extends StatefulWidget {
  final bool isDark;
  const _ThinkingText({required this.isDark});

  @override
  State<_ThinkingText> createState() => _ThinkingTextState();
}

class _ThinkingTextState extends State<_ThinkingText>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int _dotCount = 1;
  int _messageIndex = 0;

  final List<String> _messages = [
    'Thinking',
    'Analyzing',
    'Processing',
    'Generating response',
  ];

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          duration: const Duration(milliseconds: 500),
          vsync: this,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            setState(() {
              _dotCount = (_dotCount % 3) + 1;
              if (_dotCount == 1) {
                _messageIndex = (_messageIndex + 1) % _messages.length;
              }
            });
            _controller.reset();
            _controller.forward();
          }
        });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _messages[_messageIndex],
          style: TextStyle(
            color: widget.isDark ? Colors.white70 : Colors.black54,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(
          width: 24,
          child: Text(
            '.' * _dotCount,
            style: TextStyle(
              color: AppTheme.primaryColor,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

/// Shimmer loading line for skeleton effect
class _ShimmerLine extends StatefulWidget {
  final double width;
  final int delay;
  final bool isDark;

  const _ShimmerLine({
    required this.width,
    required this.delay,
    required this.isDark,
  });

  @override
  State<_ShimmerLine> createState() => _ShimmerLineState();
}

class _ShimmerLineState extends State<_ShimmerLine>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _shimmerAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _shimmerAnimation = Tween<double>(
      begin: -1.0,
      end: 2.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) {
        _controller.repeat();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shimmerAnimation,
      builder: (context, child) {
        return FractionallySizedBox(
          widthFactor: widget.width,
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: LinearGradient(
                begin: Alignment(_shimmerAnimation.value - 1, 0),
                end: Alignment(_shimmerAnimation.value, 0),
                colors: widget.isDark
                    ? [
                        Colors.white.withOpacity(0.05),
                        Colors.white.withOpacity(0.15),
                        Colors.white.withOpacity(0.05),
                      ]
                    : [
                        Colors.black.withOpacity(0.05),
                        Colors.black.withOpacity(0.12),
                        Colors.black.withOpacity(0.05),
                      ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Beautiful pill-style model tabs for multiple AI responses
class _ModelTabsWidget extends StatefulWidget {
  final List<AiResponse> responses;
  final Color Function(String) getModelColor;
  final Widget Function(bool) buildThinkingAnimation;

  const _ModelTabsWidget({
    required this.responses,
    required this.getModelColor,
    required this.buildThinkingAnimation,
  });

  @override
  State<_ModelTabsWidget> createState() => _ModelTabsWidgetState();
}

class _ModelTabsWidgetState extends State<_ModelTabsWidget> {
  int _selectedIndex = 0;

  Widget _buildErrorWidget(String content, bool isDark) {
    final errorMessage = content
        .replaceFirst('⚠️ ', '')
        .replaceFirst('Error: ', '');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(isDark ? 0.15 : 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: Colors.red.shade400,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              errorMessage,
              style: TextStyle(
                color: isDark ? Colors.red.shade300 : Colors.red.shade700,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedResponse = widget.responses[_selectedIndex];
    final modelColor = widget.getModelColor(selectedResponse.modelName);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Pill-style model selector
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: widget.responses.asMap().entries.map((entry) {
                final index = entry.key;
                final response = entry.value;
                final isSelected = index == _selectedIndex;
                final color = widget.getModelColor(response.modelName);

                return GestureDetector(
                  onTap: () => setState(() => _selectedIndex = index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: EdgeInsets.only(
                      right: index < widget.responses.length - 1 ? 10 : 0,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? LinearGradient(
                              colors: [color, color.withOpacity(0.7)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      color: isSelected
                          ? null
                          : (isDark
                                ? Colors.white.withOpacity(0.08)
                                : Colors.black.withOpacity(0.05)),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? color.withOpacity(0.5)
                            : (isDark
                                  ? Colors.white.withOpacity(0.1)
                                  : Colors.black.withOpacity(0.08)),
                        width: 1.5,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: color.withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Model icon
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white.withOpacity(0.25)
                                : color.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.smart_toy_rounded,
                            size: 12,
                            color: isSelected ? Colors.white : color,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Model name
                        Text(
                          response.modelName.length > 14
                              ? '${response.modelName.substring(0, 14)}...'
                              : response.modelName,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : (isDark ? Colors.white70 : Colors.black87),
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                        // Loading indicator
                        if (response.content.isEmpty) ...[
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(
                                isSelected ? Colors.white : color,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),

        // Response content card
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: Container(
            key: ValueKey(_selectedIndex),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF1E1E2E).withOpacity(0.7)
                  : Colors.white.withOpacity(0.85),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: modelColor.withOpacity(0.2),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withOpacity(0.25)
                      : modelColor.withOpacity(0.1),
                  blurRadius: 16,
                  spreadRadius: 1,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header with gradient
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            modelColor.withOpacity(isDark ? 0.15 : 0.1),
                            Colors.transparent,
                          ],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: modelColor.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.auto_awesome,
                              size: 14,
                              color: modelColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              selectedResponse.modelName,
                              style: TextStyle(
                                color: modelColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          // Copy button
                          if (selectedResponse.content.isNotEmpty)
                            IconButton(
                              icon: Icon(
                                Icons.copy_rounded,
                                size: 18,
                                color: isDark ? Colors.white38 : Colors.black38,
                              ),
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: selectedResponse.content),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text('Copied!'),
                                    behavior: SnackBarBehavior.floating,
                                    duration: const Duration(seconds: 1),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                );
                              },
                              tooltip: 'Copy',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Content
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: selectedResponse.content.isEmpty
                          ? widget.buildThinkingAnimation(isDark)
                          : selectedResponse.content.startsWith('⚠️')
                          ? _buildErrorWidget(selectedResponse.content, isDark)
                          : MarkdownBody(
                              data: selectedResponse.content,
                              styleSheet: MarkdownStyleSheet(
                                p: TextStyle(
                                  color: isDark ? Colors.white : Colors.black87,
                                  fontSize: 15,
                                  height: 1.6,
                                ),
                                code: TextStyle(
                                  backgroundColor: isDark
                                      ? Colors.black.withOpacity(0.3)
                                      : Colors.grey.withOpacity(0.1),
                                  color: modelColor,
                                  fontFamily: 'monospace',
                                ),
                                codeblockDecoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.black.withOpacity(0.3)
                                      : Colors.grey.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
