import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// Shared Control Room tab bar for every `/checklist/*` screen.
class ChecklistTabBar extends ConsumerWidget {
  const ChecklistTabBar({
    super.key,
    required this.currentRoute,
  });

  final String currentRoute;

  static const List<String> _routes = <String>[
    '/checklist/items',
    '/checklist/categories',
    '/checklist/option-sets',
    '/checklist/templates',
  ];

  void _navigate(BuildContext context, String route) {
    if (route == currentRoute) return;
    try {
      context.go(route);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final selected = _routes.contains(currentRoute) ? currentRoute : _routes.first;

    return PtTabBar<String>(
      key: const Key('checklist-tab-strip'),
      values: _routes,
      selected: selected,
      labelOf: (route) => switch (route) {
        '/checklist/categories' =>
          strings(PlatformAdminKeys.tabChecklistCategories),
        '/checklist/option-sets' =>
          strings(PlatformAdminKeys.tabChecklistOptionSets),
        '/checklist/templates' =>
          strings(PlatformAdminKeys.tabChecklistTemplates),
        _ => strings(PlatformAdminKeys.tabChecklistItems),
      },
      onChanged: (route) => _navigate(context, route),
    );
  }
}

/// Config health status pill linking to `/checklist/health`.
class ChecklistHealthPill extends ConsumerWidget {
  const ChecklistHealthPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final health = ref.watch(configHealthProvider).asData?.value;
    if (health == null) return const SizedBox.shrink();

    final issues = health.checks.where((c) => !c.ok).length;
    final healthy = health.healthy && issues == 0;
    final label = healthy
        ? '${strings(PlatformAdminKeys.pageHealthTitle)} · ${strings(PlatformAdminKeys.checklistHealthSeverityBadgeHealthy)}'
        : '${strings(PlatformAdminKeys.pageHealthTitle)} · ${strings(issues == 1 ? PlatformAdminKeys.checklistHealthIssuesOne : PlatformAdminKeys.checklistHealthIssuesMany, {'count': '$issues'})}';

    final type = context.ptType;
    final colors = ptToneColors(healthy ? PtTone.success : PtTone.warning);

    return Material(
      key: const Key('checklist-health-btn'),
      color: colors.bg,
      borderRadius: BorderRadius.circular(PtShape.pill),
      child: InkWell(
        onTap: () {
          try {
            context.go('/checklist/health');
          } catch (_) {}
        },
        borderRadius: BorderRadius.circular(PtShape.pill),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  healthy
                      ? Icons.check_circle_outline_rounded
                      : Icons.warning_amber_rounded,
                  size: 16,
                  color: colors.fg,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: type.meta.copyWith(
                    color: colors.fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Standard Control Room page header used by Checklist tabs.
///
/// Places [ChecklistHealthPill] next to [primaryAction] at `>= 1024`, and
/// auto-width below the title/subtitle at `< 1024`.
class ChecklistPageHeader extends StatelessWidget {
  const ChecklistPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.primaryAction,
    this.showHealth = true,
  });

  final String title;
  final String subtitle;
  final Widget? primaryAction;
  final bool showHealth;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final isDesktop = MediaQuery.sizeOf(context).width >= PtBreakpoints.tablet;

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: type.display),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(subtitle, style: type.meta),
        ],
      ],
    );

    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleBlock,
          if (showHealth) ...[
            const SizedBox(height: 10),
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: ChecklistHealthPill(),
            ),
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleBlock),
        if (showHealth) ...[
          const SizedBox(width: 12),
          const ChecklistHealthPill(),
        ],
        if (primaryAction != null) ...[
          const SizedBox(width: 12),
          primaryAction!,
        ],
      ],
    );
  }
}
