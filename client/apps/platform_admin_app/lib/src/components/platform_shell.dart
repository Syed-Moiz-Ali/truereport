import 'package:flutter/material.dart';

import '../platform_theme.dart';

/// Consistent page frame: top-aligned, max-width constrained, with the same
/// horizontal/vertical rhythm on every Platform Admin screen.
class PlatformPage extends StatelessWidget {
  const PlatformPage({
    super.key,
    required this.child,
    this.maxWidth = 1240,
    this.padding,
    this.footer,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  /// Keeps the page's primary actions visible while the body scrolls.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 700;
        final body = SingleChildScrollView(
          padding:
              padding ??
              EdgeInsets.fromLTRB(
                compact ? 16 : 24,
                compact ? 16 : 24,
                compact ? 16 : 24,
                36,
              ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        );
        final footer = this.footer;
        if (footer == null) return body;
        return Column(
          children: [
            Expanded(child: body),
            Container(
              padding: EdgeInsets.fromLTRB(
                compact ? 16 : 24,
                10,
                compact ? 16 : 24,
                12,
              ),
              decoration: const BoxDecoration(
                color: PtTheme.canvas,
                border: Border(top: BorderSide(color: PtTheme.border)),
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: footer,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Consistent page heading used by every Platform Admin screen.
class PlatformPageHeader extends StatelessWidget {
  const PlatformPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.leading,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 700;
        final titleBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: PtTheme.pageTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: PtTheme.bodyMuted,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 8)],
                  Expanded(child: titleBlock),
                ],
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            Expanded(child: titleBlock),
            if (actions.isNotEmpty) ...[
              const SizedBox(width: 16),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: actions,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Standard section card used by configuration screens.
class PlatformSectionCard extends StatelessWidget {
  const PlatformSectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: PtTheme.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PtTheme.border),
      ),
      child: child,
    );
  }
}
