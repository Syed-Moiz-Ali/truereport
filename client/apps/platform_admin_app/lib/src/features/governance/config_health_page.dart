import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../checklist/checklist_health_labels.dart';

/// Owning route for a health check entity type, or `null` when unknown.
String? healthEntityRoute(String entityType) =>
    switch (entityType.trim().toUpperCase()) {
      'ITEM' => '/checklist/items',
      'OPTION_SET' => '/checklist/option-sets',
      'TEMPLATE' => '/checklist/templates',
      'LANGUAGE' => '/profile/languages',
      'DOCUMENT_TYPE' => '/reports/document-types',
      'CATEGORY' => '/checklist/categories',
      _ => null,
    };

/// Config health workspace at `/checklist/health`.
class ConfigHealthPage extends ConsumerStatefulWidget {
  const ConfigHealthPage({super.key, this.initialEntity = ''});

  final String initialEntity;

  @override
  ConsumerState<ConfigHealthPage> createState() => _ConfigHealthPageState();
}

class _ConfigHealthPageState extends ConsumerState<ConfigHealthPage> {
  late String _entityFilter;

  @override
  void initState() {
    super.initState();
    _entityFilter = widget.initialEntity.trim().toUpperCase();
  }

  @override
  void didUpdateWidget(covariant ConfigHealthPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialEntity != widget.initialEntity) {
      _entityFilter = widget.initialEntity.trim().toUpperCase();
    }
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _setEntityFilter(String next) {
    setState(() => _entityFilter = next);
    final uri = Uri(
      path: '/checklist/health',
      queryParameters: next.isEmpty ? null : <String, String>{'entity': next},
    );
    try {
      context.replace(uri.toString());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final healthAsync = ref.watch(configHealthProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final languageCode = Localizations.localeOf(context).languageCode;

    final refreshButton = PtButton(
      key: const Key('config-health-refresh'),
      label: strings(CommonKeys.buttonRefresh),
      icon: Icons.refresh_rounded,
      onPressed: () => ref.invalidate(configHealthProvider),
    );

    final floatingAction = !isDesktop
        ? PtFloatingAction(
            key: const Key('config-health-refresh'),
            label: strings(CommonKeys.buttonRefresh),
            icon: Icons.refresh_rounded,
            onPressed: () => ref.invalidate(configHealthProvider),
          )
        : null;

    return PtShell(
      currentRoute: '/checklist/items',
      onNavigate: _navigate,
      floatingAction: floatingAction,
      child: SingleChildScrollView(
        padding: context.ptGutterInsets.add(
          EdgeInsets.only(top: 24, bottom: isDesktop ? 32 : 180),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: PtLayout.maxContent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    PtIconButton(
                      key: const Key('config-health-back'),
                      icon: Icons.arrow_back_rounded,
                      semanticLabel: strings(CommonKeys.buttonBack),
                      onPressed: () => _navigate('/checklist/items'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings(PlatformAdminKeys.pageHealthTitle),
                        style: type.display,
                      ),
                    ),
                    if (isDesktop) refreshButton,
                  ],
                ),
                const SizedBox(height: 16),
                healthAsync.when(
                  loading: () => const PtSkeleton(
                    key: Key('config-health-loading'),
                    height: 280,
                  ),
                  error: (_, _) => PtError(
                    key: const Key('config-health-error'),
                    message: strings(CommonKeys.stateError),
                    retryLabel: strings(CommonKeys.buttonRetry),
                    onRetry: () => ref.invalidate(configHealthProvider),
                  ),
                  data: (health) => _buildBody(
                    context,
                    strings,
                    type,
                    health,
                    languageCode: languageCode,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    UiStrings strings,
    PtType type,
    ConfigHealth health, {
    required String languageCode,
  }) {
    final issueChecks = health.checks.where((c) => !c.ok).toList();
    final issueCount = issueChecks.length;
    final okCount = health.checks.length - issueCount;

    final entityTypes = <String>{
      for (final c in health.checks)
        if (c.resolvedEntityType.isNotEmpty) c.resolvedEntityType,
    }.toList()..sort();

    final effectiveFilter = entityTypes.contains(_entityFilter)
        ? _entityFilter
        : '';

    final filtered = effectiveFilter.isEmpty
        ? health.checks
        : health.checks
              .where((c) => c.resolvedEntityType == effectiveFilter)
              .toList(growable: false);

    final groups = _groupBySeverity(filtered);

    final bannerMessage = health.healthy
        ? strings(PlatformAdminKeys.checklistHealthAllHealthyTitle)
        : strings(
            issueCount == 1
                ? PlatformAdminKeys.checklistHealthIssuesOne
                : PlatformAdminKeys.checklistHealthIssuesMany,
            {'count': '$issueCount'},
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtLiveCounter(
          key: const Key('config-health-issue-count'),
          label: bannerMessage,
          value: '',
          child: PtBanner(
            key: const Key('config-health-banner'),
            tone: health.healthy ? PtTone.success : PtTone.warning,
            message: bannerMessage,
          ),
        ),
        const SizedBox(height: 16),
        if (health.healthy && issueCount == 0)
          PtSurface(
            key: const Key('config-health-all-healthy'),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings(PlatformAdminKeys.checklistHealthAllHealthyTitle),
                  style: type.panelTitle,
                ),
                const SizedBox(height: 6),
                Text(
                  strings(PlatformAdminKeys.checklistHealthAllHealthyBody),
                  style: type.meta,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    PtPill(
                      label:
                          '${strings(PlatformAdminKeys.checklistHealthTotalChecks)}: ${health.checks.length}',
                      tone: PtTone.info,
                      showDot: false,
                    ),
                    PtPill(
                      label: '${strings(CommonKeys.statusHealthy)}: $okCount',
                      tone: PtTone.success,
                      showDot: false,
                    ),
                    PtPill(
                      label:
                          '${strings(PlatformAdminKeys.checklistHealthIssuesFound)}: $issueCount',
                      tone: PtTone.neutral,
                      showDot: false,
                    ),
                  ],
                ),
              ],
            ),
          )
        else ...[
          if (entityTypes.isNotEmpty) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox(
                width: 280,
                child: DropdownButtonFormField<String>(
                  key: const Key('config-health-entity-filter'),
                  initialValue: effectiveFilter,
                  isExpanded: true,
                  style: type.body,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: PtPalette.card,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: PtPalette.border),
                    ),
                  ),
                  items: [
                    DropdownMenuItem<String>(
                      value: '',
                      child: Text(strings(CommonKeys.filterAll)),
                    ),
                    for (final entity in entityTypes)
                      DropdownMenuItem<String>(
                        value: entity,
                        child: Text(entity),
                      ),
                  ],
                  onChanged: (v) => _setEntityFilter(v ?? ''),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          for (final entry in groups.entries) ...[
            PtSectionHeader(
              title:
                  '${healthSeverityLabel(ref, entry.key)} · ${entry.value.length}',
            ),
            const SizedBox(height: 8),
            for (final check in entry.value) ...[
              _buildCheckCard(
                context,
                strings,
                type,
                check,
                languageCode: languageCode,
              ),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ],
    );
  }

  Widget _buildCheckCard(
    BuildContext context,
    UiStrings strings,
    PtType type,
    HealthCheck check, {
    required String languageCode,
  }) {
    final tone = switch (check.tone.trim().toLowerCase()) {
      'success' || 'positive' => PtTone.success,
      'warning' || 'caution' => PtTone.warning,
      'danger' || 'error' || 'negative' || 'critical' => PtTone.danger,
      _ => check.ok ? PtTone.success : PtTone.warning,
    };
    final route = healthEntityRoute(check.resolvedEntityType);
    final preview = check.references.take(3).toList(growable: false);
    final remaining = check.references.length - preview.length;
    final message = healthCheckMessage(
      strings,
      check,
      activeLanguage: languageCode,
    );

    return PtSurface(
      key: Key('health-check-card-${check.code}'),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      healthCheckTitle(strings, check),
                      style: type.cardTitle,
                    ),
                    if (message.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(message, style: type.body),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              PtPill(
                label: healthSeverityLabel(ref, check.severity),
                tone: tone,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PtPill(
                label: healthAffectedCountLabel(strings, check.affected),
                showDot: false,
              ),
              for (final refCode in preview)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: PtPill(label: refCode, showDot: false),
                ),
              if (remaining > 0) PtPill(label: '+$remaining', showDot: false),
            ],
          ),
          if (route != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: PtButton(
                key: Key('health-fix-${check.code}'),
                label: strings(PlatformAdminKeys.buttonHealthReview),
                variant: PtButtonVariant.tonal,
                onPressed: () => _navigate(route),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Map<String, List<HealthCheck>> _groupBySeverity(List<HealthCheck> checks) {
    int rank(String s) => switch (s.trim().toUpperCase()) {
      'CRITICAL' || 'ERROR' => 0,
      'WARN' || 'WARNING' => 1,
      'INFO' => 2,
      'OK' => 3,
      _ => 2,
    };
    final groups = <String, List<HealthCheck>>{};
    for (final c in checks) {
      groups.putIfAbsent(c.severity, () => []).add(c);
    }
    final entries = groups.entries.toList()
      ..sort((a, b) => rank(a.key).compareTo(rank(b.key)));
    return Map.fromEntries(entries);
  }
}
