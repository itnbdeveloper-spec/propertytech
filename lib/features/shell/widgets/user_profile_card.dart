import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'shell_ui/shell_tokens.dart';

/// Sidebar bottom user card — matches HTML `.side-user`.
class UserProfileCard extends StatefulWidget {
  final String name;
  final String email;
  final String? avatarUrl;
  final VoidCallback? onTap;
  final bool isCollapsed;

  const UserProfileCard({
    super.key,
    required this.name,
    required this.email,
    this.avatarUrl,
    this.onTap,
    this.isCollapsed = false,
  });

  @override
  State<UserProfileCard> createState() => _UserProfileCardState();
}

class _UserProfileCardState extends State<UserProfileCard> {
  bool _hover = false;

  String get _initials {
    final name = widget.name.trim();
    if (name.isEmpty) return 'PK';
    return name
        .split(' ')
        .where((e) => e.isNotEmpty)
        .map((e) => e[0])
        .take(2)
        .join()
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isCollapsed) {
      return Tooltip(
        message: widget.name.isNotEmpty ? widget.name : 'User',
        child: InkWell(
          onTap: widget.onTap ?? () => context.go('/profile'),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: CircleAvatar(
                radius: 14,
                backgroundColor: ShellTokens.greenBgOf(context),
                child: Text(
                  _initials,
                  style: TextStyle(
                    color: ShellTokens.greenOf(context),
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap ?? () => context.go('/profile'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: _hover
                ? ShellTokens.greenBgOf(context)
                : ShellTokens.topbarBg(context),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _hover
                  ? ShellTokens.greenLineOf(context)
                  : ShellTokens.line(context),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFFD1FAE5),
                child: Text(
                  _initials,
                  style: TextStyle(
                    color: ShellTokens.green,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.name.isNotEmpty ? widget.name : 'User',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ShellTokens.ink2(context).withValues(alpha: 1),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    Text(
                      widget.email.isNotEmpty ? widget.email : 'Profile',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ShellTokens.ink2(context).withValues(alpha: 0.65),
                        fontSize: 10.5,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: _hover
                    ? ShellTokens.greenOf(context)
                    : const Color(0xFF9CA3AF),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
