import 'package:flutter/material.dart';
import '../../features/search/models/typing_user_model.dart';
import '../theme/app_theme.dart';

/// WhatsApp-style typing indicator widget for group chats
/// Shows stacked avatars and animated dots with user names
class TypingIndicatorWidget extends StatefulWidget {
  final List<TypingUser> typingUsers;
  final bool isDark;

  const TypingIndicatorWidget({
    super.key,
    required this.typingUsers,
    required this.isDark,
  });

  @override
  State<TypingIndicatorWidget> createState() => _TypingIndicatorWidgetState();
}

class _TypingIndicatorWidgetState extends State<TypingIndicatorWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _dot1Animation;
  late Animation<double> _dot2Animation;
  late Animation<double> _dot3Animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat();

    // Staggered dot animations
    _dot1Animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.4, curve: Curves.easeInOut),
      ),
    );
    _dot2Animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.2, 0.6, curve: Curves.easeInOut),
      ),
    );
    _dot3Animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.4, 0.8, curve: Curves.easeInOut),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.typingUsers.isEmpty) {
      return const SizedBox.shrink();
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: AnimatedOpacity(
        opacity: widget.typingUsers.isNotEmpty ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: widget.isDark
                ? Colors.white.withOpacity(0.05)
                : Colors.black.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Stacked avatars
              _buildStackedAvatars(),
              const SizedBox(width: 10),
              // Typing text with animated dots
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _buildTypingText(),
                        style: TextStyle(
                          color: widget.isDark ? Colors.white70 : Colors.black54,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Animated dots
                    _buildAnimatedDots(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStackedAvatars() {
    final maxVisible = 3;
    final visibleUsers = widget.typingUsers.take(maxVisible).toList();
    final extraCount = widget.typingUsers.length - maxVisible;

    return SizedBox(
      width: 24.0 + (visibleUsers.length - 1) * 16.0 + (extraCount > 0 ? 16 : 0),
      height: 24,
      child: Stack(
        children: [
          ...visibleUsers.asMap().entries.map((entry) {
            final index = entry.key;
            final user = entry.value;
            return Positioned(
              left: index * 16.0,
              child: _buildAvatar(user),
            );
          }),
          if (extraCount > 0)
            Positioned(
              left: visibleUsers.length * 16.0,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.isDark ? Colors.black : Colors.white,
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(
                    '+$extraCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAvatar(TypingUser user) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: widget.isDark ? Colors.black : Colors.white,
          width: 2,
        ),
        color: _getAvatarColor(user.name),
      ),
      child: ClipOval(
        child: user.avatar != null && user.avatar!.isNotEmpty
            ? Image.network(
                user.avatar!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _buildInitials(user.name),
              )
            : _buildInitials(user.name),
      ),
    );
  }

  Widget _buildInitials(String name) {
    final initials = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Center(
      child: Text(
        initials,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Color _getAvatarColor(String name) {
    final colors = [
      const Color(0xFF6366F1), // Indigo
      const Color(0xFF8B5CF6), // Violet
      const Color(0xFF06B6D4), // Cyan
      const Color(0xFF10B981), // Emerald
      const Color(0xFFF59E0B), // Amber
      const Color(0xFFEF4444), // Red
    ];
    final index = name.hashCode.abs() % colors.length;
    return colors[index];
  }

  String _buildTypingText() {
    if (widget.typingUsers.isEmpty) return '';
    if (widget.typingUsers.length == 1) {
      return '${widget.typingUsers.first.name} is typing';
    } else if (widget.typingUsers.length == 2) {
      return '${widget.typingUsers[0].name} and ${widget.typingUsers[1].name} are typing';
    } else {
      return '${widget.typingUsers[0].name} and ${widget.typingUsers.length - 1} others are typing';
    }
  }

  Widget _buildAnimatedDots() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildDot(_dot1Animation.value),
            const SizedBox(width: 2),
            _buildDot(_dot2Animation.value),
            const SizedBox(width: 2),
            _buildDot(_dot3Animation.value),
          ],
        );
      },
    );
  }

  Widget _buildDot(double animationValue) {
    // Bounce effect: goes up then down
    final bounce = animationValue <= 0.5
        ? animationValue * 2
        : (1 - animationValue) * 2;
    
    return Transform.translate(
      offset: Offset(0, -bounce * 4),
      child: Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(
          color: AppTheme.primaryColor.withOpacity(0.7 + bounce * 0.3),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
