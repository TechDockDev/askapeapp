import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:glassmorphism/glassmorphism.dart';
import 'package:go_router/go_router.dart';
import 'package:search_engine/core/theme/app_theme.dart';
import 'package:search_engine/features/auth/controllers/auth_controller.dart';
import 'package:search_engine/features/search/controllers/search_controller.dart';
import 'package:search_engine/features/history/providers/sessions_provider.dart';
import 'package:search_engine/features/history/models/session_model.dart';
import 'package:search_engine/core/widgets/join_group_dialog.dart';

import 'package:animate_do/animate_do.dart';

class AppDrawer extends ConsumerStatefulWidget {
  const AppDrawer({super.key});

  @override
  ConsumerState<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends ConsumerState<AppDrawer> {
  @override
  void initState() {
    super.initState();
    // Refresh sessions when drawer opens for authenticated users
    Future.microtask(() {
      final authState = ref.read(authControllerProvider);
      if (authState.isLoggedIn) {
        ref.read(sessionsProvider.notifier).refresh();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final userState = ref.watch(authControllerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = userState.user;

    return Drawer(
      backgroundColor: Colors.transparent,
      elevation: 0,
      width: 320, // Slightly wider for premium feel
      child: GlassmorphicContainer(
        width: double.infinity,
        height: double.infinity,
        borderRadius: 0,
        blur: 30,
        alignment: Alignment.center,
        border: 0,
        linearGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF0F0F23).withOpacity(0.85),
                  const Color(0xFF0F0F23).withOpacity(0.6),
                ]
              : [
                  const Color(0xFFFFFFFF).withOpacity(0.9),
                  const Color(0xFFFFFFFF).withOpacity(0.7),
                ],
        ),
        borderGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            isDark
                ? Colors.white.withOpacity(0.1)
                : Colors.black.withOpacity(0.05),
            Colors.transparent,
          ],
        ),
        child: Column(
          children: [
            // 1. Sleek Header
            _buildDrawerHeader(context, user, isDark),

            // 2. Staggered History List
            Expanded(child: _buildHistoryList(context, ref, isDark)),

            // 3. Premium Footer
            _buildAccountFooter(context, ref, user, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerHeader(BuildContext context, dynamic user, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.02)
            : Colors.black.withOpacity(0.02),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withOpacity(0.05)
                : Colors.black.withOpacity(0.05),
          ),
        ),
      ),
      child: Row(
        children: [
          // Floating Avatar
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppTheme.primaryColor, const Color(0xFF06B6D4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryColor.withOpacity(0.4),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            padding: const EdgeInsets.all(2), // Gradient border effect
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black, // Fallback background
              ),
              child: CircleAvatar(
                backgroundColor: isDark
                    ? const Color(0xFF1E1E2C)
                    : Colors.white,
                backgroundImage: user?.photoUrl != null
                    ? NetworkImage(user.photoUrl!)
                    : null,
                child: user?.photoUrl == null
                    ? Icon(
                        user != null
                            ? Icons.person_rounded
                            : Icons.person_outline_rounded,
                        color: isDark ? Colors.white : AppTheme.primaryColor,
                        size: 28,
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 16),
          // User Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  user?.name ?? 'Guest User',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                if (user?.plan == 'pro' || user?.plan == 'enterprise')
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFF7C3AED).withOpacity(0.3),
                      ),
                    ),
                    child: Text(
                      user.plan.toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFF7C3AED),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  )
                else
                  Text(
                    user?.email ?? 'Sign in to sync history',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                if (user == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/login');
                      },
                      child: Text(
                        'Join Now →',
                        style: TextStyle(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList(BuildContext context, WidgetRef ref, bool isDark) {
    final authState = ref.watch(authControllerProvider);

    // If user is authenticated, use sessionsProvider (API)
    // If guest, use local historyProvider
    if (authState.isLoggedIn) {
      return _buildAuthenticatedHistoryList(context, ref, isDark);
    } else {
      return _buildGuestHistoryList(context, ref, isDark);
    }
  }

  /// History list for authenticated users (from API via sessionsProvider)
  Widget _buildAuthenticatedHistoryList(
    BuildContext context,
    WidgetRef ref,
    bool isDark,
  ) {
    final sessionsState = ref.watch(sessionsProvider);

    // Only show loading if we have NO sessions (cache was empty)
    // If we have sessions from cache, show them while loading in background
    if (sessionsState.isLoading && sessionsState.sessions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: AppTheme.primaryColor,
              strokeWidth: 2,
            ),
            const SizedBox(height: 16),
            Text(
              'Loading history...',
              style: TextStyle(
                color: isDark ? Colors.white38 : Colors.black38,
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    // Show empty state
    if (sessionsState.sessions.isEmpty) {
      return Center(
        child: FadeInUp(
          duration: const Duration(milliseconds: 600),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.mark_chat_unread_outlined,
                size: 48,
                color: isDark ? Colors.white12 : Colors.black12,
              ),
              const SizedBox(height: 16),
              Text(
                'Start a new journey',
                style: TextStyle(
                  color: isDark ? Colors.white24 : Colors.black26,
                  fontSize: 14,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Show sessions list
    return _SessionsListWidget(
      sessions: sessionsState.sessions,
      selectedSessionId: sessionsState.selectedSessionId,
      isDark: isDark,
      ref: ref,
    );
  }

  /// History list for guest users (local storage via historyProvider)
  Widget _buildGuestHistoryList(
    BuildContext context,
    WidgetRef ref,
    bool isDark,
  ) {
    final history = ref.watch(historyProvider);
    final currentConversationId = ref.watch(currentConversationIdProvider);

    if (history.isEmpty) {
      return Center(
        child: FadeInUp(
          duration: const Duration(milliseconds: 600),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.mark_chat_unread_outlined,
                size: 48,
                color: isDark ? Colors.white12 : Colors.black12,
              ),
              const SizedBox(height: 16),
              Text(
                'Start a new journey',
                style: TextStyle(
                  color: isDark ? Colors.white24 : Colors.black26,
                  fontSize: 14,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _HistoryListWithSearch(
      history: history,
      currentConversationId: currentConversationId,
      isDark: isDark,
      ref: ref,
    );
  }

  Widget _buildAccountFooter(
    BuildContext context,
    WidgetRef ref,
    dynamic user,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      // Glass effect for footer separation
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withOpacity(0.1)
            : Colors.white.withOpacity(0.2),
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withOpacity(0.05)
                : Colors.black.withOpacity(0.05),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            if (user != null) ...[
              // Upgrade Button
              _buildFooterButton(
                context,
                icon: Icons.rocket_launch_rounded,
                label: 'Upgrade Plan',
                onTap: () {
                  Navigator.pop(context);
                  context.push('/plans');
                },
                isDark: isDark,
                isPrimary: true,
              ),
              const SizedBox(height: 12),
              // Account Button
              _buildFooterButton(
                context,
                icon: Icons.settings_rounded,
                label: 'Settings',
                onTap: () {
                  Navigator.pop(context);
                  context.push('/account');
                },
                isDark: isDark,
              ),
              const SizedBox(height: 12),
              // Join Group Button
              _buildFooterButton(
                context,
                icon: Icons.group_add_rounded,
                label: 'Join Group',
                onTap: () {
                  Navigator.pop(context);
                  JoinGroupDialog.show(context);
                },
                isDark: isDark,
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    context.push('/login');
                  },
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Sign In to Sync'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 8,
                    shadowColor: AppTheme.primaryColor.withOpacity(0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFooterButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
    bool isPrimary = false,
  }) {
    final color = isPrimary
        ? const Color(0xFF7C3AED)
        : (isDark ? Colors.white70 : Colors.black87);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isPrimary
              ? color.withOpacity(0.1)
              : (isDark
                    ? Colors.white.withOpacity(0.05)
                    : Colors.black.withOpacity(0.03)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isPrimary ? color.withOpacity(0.2) : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: isPrimary ? FontWeight.bold : FontWeight.w500,
                fontSize: 14,
              ),
            ),
            const Spacer(),
            if (isPrimary)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'PRO',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            else
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: isDark ? Colors.white30 : Colors.black26,
              ),
          ],
        ),
      ),
    );
  }
}

/// Stateful widget for history list with search and delete functionality
class _HistoryListWithSearch extends StatefulWidget {
  final List<Map<String, dynamic>> history;
  final String? currentConversationId;
  final bool isDark;
  final WidgetRef ref;

  const _HistoryListWithSearch({
    required this.history,
    required this.currentConversationId,
    required this.isDark,
    required this.ref,
  });

  @override
  State<_HistoryListWithSearch> createState() => _HistoryListWithSearchState();
}

class _HistoryListWithSearchState extends State<_HistoryListWithSearch> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filteredHistory {
    if (_searchQuery.isEmpty) return widget.history;
    return widget.history
        .where(
          (item) => (item['query'] as String? ?? '').toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ),
        )
        .toList();
  }

  void _showDeleteConfirmation(
    BuildContext context,
    Map<String, dynamic> item,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.isDark ? const Color(0xFF1A1A2E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.delete_outline,
                color: Colors.red,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Delete Chat',
              style: TextStyle(
                color: widget.isDark ? Colors.white : Colors.black87,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to delete this chat?\n\n"${item['query']}"',
          style: TextStyle(
            color: widget.isDark ? Colors.white70 : Colors.black54,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: widget.isDark ? Colors.white54 : Colors.black54,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              final deletedId = item['id'] as String;
              final currentId = widget.currentConversationId;

              // Delete from history
              widget.ref
                  .read(historyProvider.notifier)
                  .deleteHistoryItem(deletedId);

              // If deleting current conversation, reset to new empty chat
              if (deletedId == currentId) {
                widget.ref
                    .read(searchControllerProvider.notifier)
                    .startNewChat();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredHistory = _filteredHistory;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Container(
            decoration: BoxDecoration(
              color: widget.isDark
                  ? Colors.white.withOpacity(0.05)
                  : Colors.black.withOpacity(0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.isDark
                    ? Colors.white.withOpacity(0.1)
                    : Colors.black.withOpacity(0.05),
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              style: TextStyle(
                color: widget.isDark ? Colors.white : Colors.black87,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: 'Search chats...',
                hintStyle: TextStyle(
                  color: widget.isDark ? Colors.white38 : Colors.black38,
                  fontSize: 14,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: widget.isDark ? Colors.white38 : Colors.black38,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: widget.isDark
                              ? Colors.white38
                              : Colors.black38,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
        ),

        // Section Title
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 12),
          child: Text(
            _searchQuery.isEmpty
                ? 'RECENT SESSIONS'
                : '${filteredHistory.length} RESULT${filteredHistory.length != 1 ? 'S' : ''}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              color: widget.isDark ? Colors.white38 : Colors.black38,
            ),
          ),
        ),

        // History List
        Expanded(
          child: filteredHistory.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 40,
                        color: widget.isDark ? Colors.white12 : Colors.black12,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No matches found',
                        style: TextStyle(
                          color: widget.isDark
                              ? Colors.white24
                              : Colors.black26,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  itemCount: filteredHistory.length,
                  physics: const BouncingScrollPhysics(),
                  itemBuilder: (context, index) {
                    final item = filteredHistory[index];
                    final isSelected =
                        item['id'] == widget.currentConversationId;

                    return Dismissible(
                      key: Key(item['id']),
                      direction: DismissDirection.endToStart,
                      confirmDismiss: (direction) async {
                        _showDeleteConfirmation(context, item);
                        return false;
                      },
                      background: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                      ),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: isSelected
                              ? (widget.isDark
                                    ? Colors.white.withOpacity(0.08)
                                    : Colors.black.withOpacity(0.04))
                              : Colors.transparent,
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.only(
                            left: 16,
                            right: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          dense: true,
                          leading: Icon(
                            isSelected
                                ? Icons.chat_bubble
                                : Icons.chat_bubble_outline,
                            size: 16,
                            color: isSelected
                                ? AppTheme.primaryColor
                                : (widget.isDark
                                      ? Colors.white30
                                      : Colors.black38),
                          ),
                          title: Text(
                            item['query'],
                            style: TextStyle(
                              color: widget.isDark
                                  ? (isSelected ? Colors.white : Colors.white70)
                                  : (isSelected
                                        ? Colors.black
                                        : Colors.black87),
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              fontSize: 13.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: widget.isDark
                                  ? Colors.white24
                                  : Colors.black26,
                            ),
                            onPressed: () =>
                                _showDeleteConfirmation(context, item),
                            tooltip: 'Delete',
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            widget.ref
                                .read(searchControllerProvider.notifier)
                                .loadConversation(item['id']);
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Widget to display sessions list for authenticated users
class _SessionsListWidget extends StatefulWidget {
  final List<SessionModel> sessions;
  final String? selectedSessionId;
  final bool isDark;
  final WidgetRef ref;

  const _SessionsListWidget({
    required this.sessions,
    required this.selectedSessionId,
    required this.isDark,
    required this.ref,
  });

  @override
  State<_SessionsListWidget> createState() => _SessionsListWidgetState();
}

class _SessionsListWidgetState extends State<_SessionsListWidget> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<SessionModel> get _filteredSessions {
    if (_searchQuery.isEmpty) return widget.sessions;
    return widget.sessions
        .where(
          (s) => s.title.toLowerCase().contains(_searchQuery.toLowerCase()),
        )
        .toList();
  }

  void _showDeleteConfirmation(BuildContext context, SessionModel session) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.isDark ? const Color(0xFF1A1A2E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.delete_outline,
                color: Colors.red,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Delete Chat',
              style: TextStyle(
                color: widget.isDark ? Colors.white : Colors.black87,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          'Delete "${session.title}"?',
          style: TextStyle(
            color: widget.isDark ? Colors.white70 : Colors.black54,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: widget.isDark ? Colors.white54 : Colors.black54,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.ref
                  .read(sessionsProvider.notifier)
                  .deleteSession(session.sessionId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredSessions;

    return Column(
      children: [
        // Search Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            style: TextStyle(
              color: widget.isDark ? Colors.white : Colors.black87,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: 'Search chats...',
              hintStyle: TextStyle(
                color: widget.isDark ? Colors.white38 : Colors.black38,
              ),
              prefixIcon: Icon(
                Icons.search,
                color: widget.isDark ? Colors.white38 : Colors.black38,
                size: 20,
              ),
              filled: true,
              fillColor: widget.isDark
                  ? Colors.white.withOpacity(0.05)
                  : Colors.black.withOpacity(0.03),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        // Sessions List with Groups
        Expanded(child: _buildCategorizedList(filtered)),
      ],
    );
  }

  Widget _buildCategorizedList(List<SessionModel> sessions) {
    if (sessions.isEmpty) {
      return Center(
        child: Text(
          'No chats found',
          style: TextStyle(
            color: widget.isDark ? Colors.white24 : Colors.black26,
          ),
        ),
      );
    }

    // Separate group chats vs solo chats
    final groupChats = sessions.where((s) => s.participantsCount > 0).toList();
    final soloChats = sessions.where((s) => s.participantsCount == 0).toList();

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        // Group Chats Section
        if (groupChats.isNotEmpty) ...[
          _buildSectionHeader(
            'GROUP CHATS',
            Icons.groups_rounded,
            Colors.purple,
          ),
          ...groupChats.asMap().entries.map(
            (e) => _buildSessionTile(e.value, e.key, isGroup: true),
          ),
          const SizedBox(height: 16),
        ],
        // Solo Chats Section
        if (soloChats.isNotEmpty) ...[
          _buildSectionHeader('RECENT CHATS', Icons.chat_bubble_outline, null),
          ...soloChats.asMap().entries.map(
            (e) => _buildSessionTile(
              e.value,
              e.key + groupChats.length,
              isGroup: false,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, Color? accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: (accentColor ?? AppTheme.primaryColor).withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 14,
              color:
                  accentColor ??
                  (widget.isDark ? Colors.white54 : Colors.black45),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color:
                  accentColor ??
                  (widget.isDark ? Colors.white24 : Colors.black26),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionTile(
    SessionModel session,
    int index, {
    required bool isGroup,
  }) {
    final isSelected = session.sessionId == widget.selectedSessionId;
    final accentColor = isGroup ? Colors.purple : AppTheme.primaryColor;

    return FadeInLeft(
      delay: Duration(milliseconds: index * 40),
      duration: const Duration(milliseconds: 300),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: [
                    accentColor.withOpacity(0.2),
                    accentColor.withOpacity(0.05),
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(14),
          border: isSelected
              ? Border.all(color: accentColor.withOpacity(0.3), width: 1)
              : null,
        ),
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 2,
          ),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: isGroup
                  ? LinearGradient(
                      colors: [Colors.purple.shade400, Colors.purple.shade700],
                    )
                  : null,
              color: isGroup
                  ? null
                  : (widget.isDark
                        ? Colors.white10
                        : Colors.black.withOpacity(0.05)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isGroup
                  ? Icons.groups_rounded
                  : Icons.chat_bubble_outline_rounded,
              size: isGroup ? 18 : 16,
              color: isGroup
                  ? Colors.white
                  : (isSelected
                        ? accentColor
                        : (widget.isDark ? Colors.white38 : Colors.black38)),
            ),
          ),
          title: Text(
            session.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isSelected
                  ? accentColor
                  : (widget.isDark ? Colors.white70 : Colors.black87),
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              fontSize: 13.5,
            ),
          ),
          subtitle: isGroup
              ? Text(
                  '${session.participantsCount} models • ${session.messageCount} messages',
                  style: TextStyle(
                    fontSize: 11,
                    color: widget.isDark ? Colors.white30 : Colors.black38,
                  ),
                )
              : null,
          trailing: IconButton(
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: widget.isDark ? Colors.white24 : Colors.black26,
            ),
            onPressed: () => _showDeleteConfirmation(context, session),
          ),
          onTap: () {
            Navigator.pop(context);
            widget.ref
                .read(sessionsProvider.notifier)
                .selectSession(session.sessionId);
            widget.ref
                .read(searchControllerProvider.notifier)
                .loadConversation(session.sessionId);
          },
        ),
      ),
    );
  }
}
