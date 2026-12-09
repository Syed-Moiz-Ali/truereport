import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// Shared Control Room tab strip + Config health status action for every
/// `/checklist/*` screen.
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
    final healthAsync = ref.watch(configHealthProvider);
    final selected = _routes.contains(currentRoute) ? currentRoute : _routes.first;
    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.tablet;

    final tabs = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 360, maxWidth: 540),
        child: PtSegmented<String>(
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
        ),
      ),
    );

    final health = healthAsync.asData?.value;
    final Widget? healthAction;
    if (health == null) {
      healthAction = null;
    } else {
      final issues = health.checks.where((c) => !c.ok).length;
      final healthy = health.healthy && issues == 0;
      final label = healthy
          ? '${strings(PlatformAdminKeys.pageHealthTitle)} · ${strings(PlatformAdminKeys.checklistHealthSeverityBadgeHealthy)}'
          : '${strings(PlatformAdminKeys.pageHealthTitle)} · ${strings(issues == 1 ? PlatformAdminKeys.checklistHealthIssuesOne : PlatformAdminKeys.checklistHealthIssuesMany, {'count': '$issues'})}';
      healthAction = _HealthChipButton(
        key: const Key('checklist-health-btn'),
        label: label,
        healthy: healthy,
        onTap: () => _navigate(context, '/checklist/health'),
      );
    }

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(child: tabs),
          if (healthAction != null) ...[
            const Spacer(),
            const SizedBox(width: 12),
            healthAction,
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tabs,
        if (healthAction != null) ...[
          const SizedBox(height: 10),
          healthAction,
        ],
      ],
    );
  }
}

class _HealthChipButton extends StatelessWidget {
  const _HealthChipButton({
    required this.label,
    required this.healthy,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool healthy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final colors = ptToneColors(healthy ? PtTone.success : PtTone.warning);
    return Material(
      color: colors.bg,
      borderRadius: BorderRadius.circular(PtShape.pill),
      child: InkWell(
        onTap: onTap,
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
class ChecklistPageHeader extends StatelessWidget {
  const ChecklistPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.primaryAction,
  });

  final String title;
  final String subtitle;
  final Widget? primaryAction;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;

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

    if (!isWide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleBlock,
          if (primaryAction != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: primaryAction!,
            ),
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleBlock),
        if (primaryAction != null) ...[
          const SizedBox(width: 16),
          primaryAction!,
        ],
      ],
    );
  }
}
