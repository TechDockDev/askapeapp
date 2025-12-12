import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:animate_do/animate_do.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../search/controllers/search_controller.dart';

class HistoryPage extends ConsumerWidget {
  final bool isDrawer;
  const HistoryPage({super.key, this.isDrawer = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Use the real history from provider
    final history = ref.watch(historyProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDrawer
          ? (isDark ? const Color(0xFF1A1A2E) : Colors.white)
          : Colors.transparent,
      appBar: AppBar(
        title: const Text('Search History'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: !isDrawer,
        foregroundColor: isDark ? Colors.white : Colors.black87,
      ),
      body: history.isEmpty
          ? _buildEmptyHistory(context, isDark)
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: history.length,
              itemBuilder: (context, index) {
                final item = history[index];
                final timestamp = item['timestamp'] as String?;
                final date = timestamp != null
                    ? DateTime.tryParse(timestamp) ?? DateTime.now()
                    : DateTime.now();

                return FadeInUp(
                  delay: Duration(milliseconds: index * 100),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withOpacity(0.05)
                          : Colors.black.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withOpacity(0.1)
                            : Colors.black.withOpacity(0.1),
                      ),
                    ),
                    child: ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.history,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      title: Text(
                        item['query'] ?? 'Unknown query',
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            item['model'] ?? 'Unknown model',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white.withOpacity(0.7)
                                  : Colors.black.withOpacity(0.7),
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            DateFormat.yMMMd().add_jm().format(date),
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white.withOpacity(0.5)
                                  : Colors.black.withOpacity(0.5),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      trailing: Icon(
                        Icons.chevron_right,
                        color: isDark ? Colors.white54 : Colors.black54,
                      ),
                      onTap: () {
                        final conversationId = item['id'] as String?;
                        if (conversationId != null) {
                          // Load the conversation
                          ref
                              .read(searchControllerProvider.notifier)
                              .loadConversation(conversationId);

                          // Navigate to search/chat page
                          if (isDrawer) {
                            Navigator.pop(context); // Close drawer
                          } else {
                            context.go('/search');
                          }
                        }
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildEmptyHistory(BuildContext context, bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.05)
                  : Colors.black.withOpacity(0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.history,
              size: 64,
              color: isDark ? Colors.white38 : Colors.black38,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'No History Yet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your search history will appear here',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.white54 : Colors.black54,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {
              if (isDrawer) {
                Navigator.pop(context);
              } else {
                context.go('/search');
              }
            },
            icon: const Icon(Icons.search),
            label: const Text('Start Searching'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
