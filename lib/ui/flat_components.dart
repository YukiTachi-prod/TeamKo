import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Computes the width for left-sided modal sheets so they always occupy at least
/// 2/3 of the available screen width.
double leftSideSheetWidth(double screenWidth) {
  final minTwoThirds = screenWidth * (2 / 3);
  if (screenWidth < 640) {
    return math.max(minTwoThirds, screenWidth * 0.94);
  }
  if (screenWidth < 960) {
    return math.max(minTwoThirds, screenWidth * 0.78);
  }
  return math.max(minTwoThirds, screenWidth * 0.68);
}

/// Presents a left-aligned modal sheet taking at least 2/3 of the screen width.
///
/// Replaces centered dialogs and narrow right drawers for primary workflows
/// (task detail, task/project editors, settings, workspaces, notifications,
/// member invites, and saved views).
Future<T?> showLeftSideSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String barrierLabel = 'Close panel',
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    barrierColor: Colors.black.withValues(
      alpha: context.palette.isDark ? 0.60 : 0.30,
    ),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialogContext, _, _) {
      final p = dialogContext.palette;
      final screenWidth = MediaQuery.sizeOf(dialogContext).width;
      final panelWidth = leftSideSheetWidth(screenWidth);

      return Align(
        alignment: Alignment.centerLeft,
        child: Material(
          elevation: 0,
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(TaskspaceTheme.sheetRadius),
            ),
            side: BorderSide(color: p.border, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: panelWidth,
            height: double.infinity,
            child: SafeArea(child: builder(dialogContext)),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(-1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

/// Consistent editorial frame for left-sided sheets: crisp header, scrollable
/// or custom body, and optional hairline-divided footer bar.
class LeftSheetScaffold extends StatelessWidget {
  const LeftSheetScaffold({
    required this.title,
    required this.body,
    this.eyebrow,
    this.subtitle,
    this.headerActions = const [],
    this.footer,
    this.onClose,
    super.key,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final List<Widget> headerActions;
  final Widget body;
  final Widget? footer;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: p.surface,
          padding: const EdgeInsets.fromLTRB(24, 18, 16, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (eyebrow != null) ...[
                      EyebrowText(eyebrow!),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...headerActions,
                  IconButton(
                    tooltip: 'Close',
                    onPressed: onClose ?? () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.border),
        Expanded(child: body),
        if (footer != null) ...[
          Divider(height: 1, color: p.border),
          Container(
            color: p.background,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: footer,
          ),
        ],
      ],
    );
  }
}

/// Editorial uppercase eyebrow / category label from theme.md Section 3.
class EyebrowText extends StatelessWidget {
  const EyebrowText(this.text, {this.color, super.key});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TaskspaceTheme.eyebrowStyle(context, color: color),
    );
  }
}

/// Standard crisp card following theme.md (8px radius, 1px hairline border,
/// barely perceptible 0 1px 2px shadow in light mode).
class FlatCard extends StatelessWidget {
  const FlatCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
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

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: p.isDark || !bordered
            ? null
            : const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
      ),
      child: Material(
        color: color ?? p.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : InkWell(
                onTap: onTap,
                customBorder: shape,
                hoverColor: p.subtleSurface.withValues(alpha: 0.55),
                child: content,
              ),
      ),
    );
  }
}

/// Crisp rectangular status/priority/tag badge (4px radius + 1px hairline border).
class FlatPill extends StatelessWidget {
  const FlatPill({
    required this.label,
    this.color,
    this.tone,
    this.icon,
    super.key,
  });

  final String label;
  final Color? color;
  final SemanticTone? tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final resolvedTone =
        tone ?? (color != null ? p.toneFor(color!) : p.neutralTone);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: resolvedTone.background,
        borderRadius: BorderRadius.circular(TaskspaceTheme.badgeRadius),
        border: Border.all(color: resolvedTone.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: resolvedTone.foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: resolvedTone.foreground,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Restrained monochrome icon container (theme.md Section 6: replace colored
/// gradient/pastel circles with crisp monochrome 1px bordered squares).
class FlatIconBadge extends StatelessWidget {
  const FlatIconBadge({
    required this.icon,
    this.color,
    this.compact = false,
    this.monochrome = true,
    super.key,
  }) : label = null;

  const FlatIconBadge.text({
    required this.label,
    this.color,
    this.compact = false,
    this.monochrome = true,
    super.key,
  }) : icon = null;

  final IconData? icon;
  final String? label;
  final Color? color;
  final bool compact;
  final bool monochrome;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = compact ? 30.0 : 36.0;
    final radius = TaskspaceTheme.controlRadius;

    final Color bg;
    final Color fg;
    final Color borderColor;

    if (monochrome || color == null) {
      bg = p.subtleSurface;
      fg = p.textPrimary;
      borderColor = p.border;
    } else {
      final tone = p.toneFor(color!);
      bg = tone.background;
      fg = tone.foreground;
      borderColor = tone.border;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 1),
      ),
      alignment: Alignment.center,
      child: icon != null
          ? Icon(icon, size: compact ? 16 : 18, color: fg)
          : Text(
              label ?? '',
              style: TextStyle(
                fontFamily: 'JetBrains Mono',
                fontFamilyFallback: TaskspaceTheme.monoFallbacks,
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
    );
  }
}

/// Clean section heading with optional eyebrow, subtitle, and trailing widget.
class FlatSectionHeader extends StatelessWidget {
  const FlatSectionHeader({
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? eyebrow;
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
              if (eyebrow != null) ...[
                EyebrowText(eyebrow!),
                const SizedBox(height: 4),
              ],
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

/// Maps task status to semantic color tokens from theme.md.
Color taskStatusColor(TaskspacePalette p, String status) => switch (status) {
  'completed' => p.positive,
  'in_progress' => p.info,
  'in_review' => p.warning,
  'todo' => p.textSecondary,
  _ => p.textMuted,
};

SemanticTone taskStatusTone(TaskspacePalette p, String status) =>
    switch (status) {
      'completed' => p.successTone,
      'in_progress' => p.infoTone,
      'in_review' => p.warningTone,
      _ => p.neutralTone,
    };

/// Maps task/project priority to semantic color tokens from theme.md.
Color priorityColor(TaskspacePalette p, String priority) => switch (priority) {
  'urgent' => p.negative,
  'high' => p.warning,
  'normal' => p.textSecondary,
  _ => p.textMuted,
};

SemanticTone priorityTone(TaskspacePalette p, String priority) =>
    switch (priority) {
      'urgent' => p.errorTone,
      'high' => p.warningTone,
      _ => p.neutralTone,
    };

/// Maps project status to semantic color tokens from theme.md.
Color projectStatusColor(TaskspacePalette p, String status) => switch (status) {
  'active' => p.info,
  'completed' => p.positive,
  'paused' => p.warning,
  _ => p.textMuted,
};

SemanticTone projectStatusTone(TaskspacePalette p, String status) =>
    switch (status) {
      'active' => p.infoTone,
      'completed' => p.successTone,
      'paused' => p.warningTone,
      _ => p.neutralTone,
    };

/// Parses a stored hex color string (`#RRGGBB`) with fallback to the editorial palette.
Color parseTagColor(String? hex, int fallbackIndex) {
  if (hex != null && hex.startsWith('#') && hex.length == 7) {
    final value = int.tryParse(hex.substring(1), radix: 16);
    if (value != null) return Color(0xFF000000 | value);
  }
  return TaskspaceTheme
      .categoryColors[fallbackIndex % TaskspaceTheme.categoryColors.length];
}
