import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../theme/app_theme.dart';

/// Dialog for creating a new group or converting an existing chat to a group.
/// Shows confirmation, then displays the session ID for sharing.
class CreateGroupDialog extends StatefulWidget {
  /// Session ID to use (for existing chats) or null (for new groups)
  final String? existingSessionId;

  /// Callback when group is created/converted, provides the sessionId
  final void Function(String sessionId)? onGroupCreated;

  const CreateGroupDialog({
    super.key,
    this.existingSessionId,
    this.onGroupCreated,
  });

  /// Show the dialog and return the sessionId if created, null if cancelled
  static Future<String?> show(
    BuildContext context, {
    String? existingSessionId,
    void Function(String sessionId)? onGroupCreated,
  }) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => CreateGroupDialog(
        existingSessionId: existingSessionId,
        onGroupCreated: onGroupCreated,
      ),
    );
  }

  @override
  State<CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<CreateGroupDialog> {
  bool _showGroupId = false;
  late String _sessionId;
  bool _copied = false;

  bool get _isNewGroup => widget.existingSessionId == null;

  @override
  void initState() {
    super.initState();
    // Generate new ID or use existing
    _sessionId = widget.existingSessionId ?? _generateSessionId();
  }

  String _generateSessionId() {
    // Generate a UUID-like string (simplified version)
    final now = DateTime.now().millisecondsSinceEpoch;
    final random = now.hashCode.abs();
    return '${random.toRadixString(36)}-${now.toRadixString(36)}';
  }

  void _copyToClipboard() async {
    await Clipboard.setData(ClipboardData(text: _sessionId));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _shareGroupId() {
    Share.share(
      'Join my group chat!\n\nGroup ID: $_sessionId\n\nOpen the app and tap "Join Group" in the menu to join.',
      subject: 'Join my group chat',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF1A1A2E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.purple.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _showGroupId ? Icons.share_rounded : Icons.group_add_rounded,
              color: Colors.purple,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _showGroupId
                  ? 'Share Group ID'
                  : (_isNewGroup ? 'Create New Group' : 'Convert to Group'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
      content: _showGroupId
          ? _buildGroupIdContent(isDark)
          : _buildConfirmContent(isDark),
      actions: _showGroupId
          ? _buildGroupIdActions(isDark)
          : _buildConfirmActions(isDark),
    );
  }

  Widget _buildConfirmContent(bool isDark) {
    return Text(
      _isNewGroup
          ? 'Are you sure you want to create a new group? You can share the group ID with others to invite them.'
          : 'Are you sure you want to make this chat into a group? Other users will be able to join using the group ID.',
      style: TextStyle(
        color: isDark ? Colors.white70 : Colors.black54,
        fontSize: 14,
        height: 1.5,
      ),
    );
  }

  List<Widget> _buildConfirmActions(bool isDark) {
    return [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(
          'Cancel',
          style: TextStyle(
            color: isDark ? Colors.white54 : Colors.black54,
          ),
        ),
      ),
      ElevatedButton(
        onPressed: () {
          setState(() => _showGroupId = true);
          widget.onGroupCreated?.call(_sessionId);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.purple,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: const Text('Create'),
      ),
    ];
  }

  Widget _buildGroupIdContent(bool isDark) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Share this Group ID with others so they can join:',
            style: TextStyle(
              color: isDark ? Colors.white70 : Colors.black54,
              fontSize: 14,
            ),
          ),
        const SizedBox(height: 12),
        // Info note about group creation
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.blue.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: Colors.blue.shade400,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your group will be created when another user joins.',
                  style: TextStyle(
                    color: Colors.blue.shade400,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withOpacity(0.05)
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.purple.withOpacity(0.3),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  _sessionId,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
              IconButton(
                onPressed: _copyToClipboard,
                icon: Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  color: _copied ? Colors.green : Colors.purple,
                  size: 20,
                ),
                tooltip: 'Copy to clipboard',
              ),
              IconButton(
                onPressed: _shareGroupId,
                icon: const Icon(
                  Icons.share_rounded,
                  color: Colors.purple,
                  size: 20,
                ),
                tooltip: 'Share',
              ),
            ],
          ),
        ),
        if (_copied)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Copied to clipboard!',
              style: TextStyle(
                color: Colors.green.shade400,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGroupIdActions(bool isDark) {
    return [
      ElevatedButton(
        onPressed: () => Navigator.pop(context, _sessionId),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: const Text('Done'),
      ),
    ];
  }
}
