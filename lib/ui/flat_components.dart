import 'package:flutter/material.dart';

import 'theme.dart';

/// Standard flat container following styling.md (18px radius, zero shadow, 1px hairline border).
class FlatCard extends StatelessWidget {
  const FlatCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.bordered = true,
    this.radius = TaskspaceTheme.cardRadius,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final bool bordered;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: bordered ? BorderSide(color: p.border, width: 1) : BorderSide.none,
    );

    final content = Padding(padding: padding, child: child);

    return Material(
      color: color ?? p.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              customBorder: shape,
              child: content,
            ),
    );
  }
}

/// Fully rounded status/priority/tag badge with semantic text + low-opacity tint.
class FlatPill extends StatelessWidget {
  const FlatPill({
    required this.label,
    this.color,
    this.icon,
    super.key,
  });

  final String label;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = color ?? p.textSecondary;
    final bg = color != null ? p.tint(color!) : p.subtleSurface;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Softly tinted rounded-rectangle icon container (40px/12px default, or 32px/10px compact).
class FlatIconBadge extends StatelessWidget {
  const FlatIconBadge({
    required this.icon,
    this.color,
    this.compact = false,
    super.key,
  }) : label = null;

  const FlatIconBadge.text({
    required this.label,
    this.color,
    this.compact = false,
    super.key,
  }) : icon = null;

  final IconData? icon;
  final String? label;
  final Color? color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tintColor = color ?? p.accent;
    final size = compact ? 32.0 : 40.0;
    final radius = compact ? 10.0 : 12.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.tint(tintColor),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: icon != null
          ? Icon(icon, size: compact ? 17 : 20, color: tintColor)
          : Text(
              label ?? '',
              style: TextStyle(
                fontSize: compact ? 12 : 13.5,
                fontWeight: FontWeight.w700,
                color: tintColor,
              ),
            ),
    );
  }
}

/// Clean section heading with optional subtitle and trailing widget.
class FlatSectionHeader extends StatelessWidget {
  const FlatSectionHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Maps task status to semantic color tokens from styling.md.
Color taskStatusColor(TaskspacePalette p, String status) => switch (status) {
  'completed' => p.positive,
  'in_progress' => p.info,
  'in_review' => p.warning,
  'todo' => p.resolved,
  _ => p.textSecondary,
};

/// Maps task/project priority to semantic color tokens from styling.md.
Color priorityColor(TaskspacePalette p, String priority) => switch (priority) {
  'urgent' => p.negative,
  'high' => p.warning,
  'normal' => p.info,
  _ => p.textSecondary,
};

/// Maps project status to semantic color tokens from styling.md.
Color projectStatusColor(TaskspacePalette p, String status) => switch (status) {
  'active' => p.info,
  'completed' => p.positive,
  'paused' => p.warning,
  _ => p.textSecondary,
};

/// Parses a stored hex color string (`#RRGGBB`) with fallback to the category palette.
Color parseTagColor(String? hex, int fallbackIndex) {
  if (hex != null && hex.startsWith('#') && hex.length == 7) {
    final value = int.tryParse(hex.substring(1), radix: 16);
    if (value != null) return Color(0xFF000000 | value);
  }
  return TaskspaceTheme
      .categoryColors[fallbackIndex % TaskspaceTheme.categoryColors.length];
}
