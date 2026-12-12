import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';

/// Read-only view of one template version ("The Bench") — renders inside
/// [WorkshopAdminShell] at `/workshop/templates/:id/versions/:versionId`
/// (and also pushed from the legacy builder).
class TemplateVersionPage extends ConsumerStatefulWidget {
  const TemplateVersionPage({
    required this.templateId,
    required this.versionId,
    super.key,
  });

  final String templateId;
  final String versionId;

  @override
  ConsumerState<TemplateVersionPage> createState() =>
      _TemplateVersionPageState();
}

class _TemplateVersionPageState extends ConsumerState<TemplateVersionPage> {
  String get _key => '${widget.templateId}\u0001${widget.versionId}';

  void _back() {
    final router = GoRouter.maybeOf(context);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (router != null) {
      router.go('/workshop/templates/${widget.templateId}');
    }
  }

  Future<void> _switchLanguage(String code) async {
    await ref
        .read(languageSelectionProvider(adminUiMessageClient).notifier)
        .useLanguage(code);
    if (!mounted) return;
    ref.invalidate(templateVersionProvider(_key));
    ref.invalidate(templateDetailProvider(widget.templateId));
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final versionAsync = ref.watch(templateVersionProvider(_key));
    final detail = ref.watch(templateDetailProvider(widget.templateId)).asData?.value;
    final templateStatuses =
        ref.watch(statusesProvider('template')).value ??
        const <ReferenceRecord>[];
    final activeLang = ref
        .watch(languageSelectionProvider(adminUiMessageClient))
        .activeLanguage;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.gutter.add(
            const EdgeInsetsDirectional.symmetric(vertical: 24),
          ),
          sliver: SliverToBoxAdapter(
            child: versionAsync.when(
              loading: () => Column(
                key: const Key('template-version-loading'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _VersionHeader(
                    title: detail?.name ?? t(WorkshopAdminKeys.readOnlyVersion),
                    versionNo: null,
                    statusPill: null,
                    publishedAt: '',
                    activeLang: activeLang,
                    onBack: _back,
                    onSwitchLang: _switchLanguage,
                  ),
                  const SizedBox(height: 20),
                  const WsSkeleton(lines: 3),
                  const SizedBox(height: 16),
                  const WsSkeleton(lines: 5),
                ],
              ),
              error: (error, _) {
                final notFound = error is AppFailure && error.statusCode == 404;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _VersionHeader(
                      title: detail?.name ?? t(WorkshopAdminKeys.readOnlyVersion),
                      versionNo: null,
                      statusPill: null,
                      publishedAt: '',
                      activeLang: activeLang,
                      onBack: _back,
                      onSwitchLang: _switchLanguage,
                    ),
                    const SizedBox(height: 16),
                    if (notFound)
                      WsEmpty(
                        key: const Key('template-version-not-found'),
                        title: t(WorkshopAdminKeys.noItems),
                        action: WsButton(
                          label: t(WorkshopAdminKeys.commonBack),
                          variant: WsButtonVariant.tonal,
                          onPressed: _back,
                        ),
                      )
                    else
                      WsError(
                        key: const Key('template-version-error'),
                        message: t(WorkshopAdminKeys.commonLoadFailed),
                        retryLabel: t(WorkshopAdminKeys.retryAction),
                        onRetry: () =>
                            ref.invalidate(templateVersionProvider(_key)),
                      ),
                  ],
                );
              },
              data: (version) {
                final statusBadge = _resolveStatus(
                  t,
                  templateStatuses,
                  version.status,
                );
                final groups = _groupByCategory(version);
                final title = (detail?.name ?? '').trim().isNotEmpty
                    ? detail!.name
                    : t(WorkshopAdminKeys.templatesVersionTitle).replaceAll(
                        '{version}',
                        wsLtr('${version.versionNo}'),
                      );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _VersionHeader(
                      title: title,
                      versionNo: version.versionNo,
                      statusPill: WsPill(
                        label: statusBadge.label,
                        tone: statusBadge.tone,
                      ),
                      publishedAt: version.publishedAt,
                      activeLang: activeLang,
                      onBack: _back,
                      onSwitchLang: _switchLanguage,
                    ),
                    const SizedBox(height: 20),
                    WsSurface(
                      key: const Key('template-version-summary'),
                      child: Text(
                        '${t(groups.length == 1 ? WorkshopAdminKeys.templatesCategoryOne : WorkshopAdminKeys.templatesCategoryMany).replaceAll('{count}', wsLtr('${groups.length}'))}'
                        ' · '
                        '${t(version.items.length == 1 ? WorkshopAdminKeys.templatesItemOne : WorkshopAdminKeys.templatesItemMany).replaceAll('{count}', wsLtr('${version.items.length}'))}',
                        style: context.wsType.cardTitle.copyWith(
                          color: WsPalette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (version.items.isEmpty)
                      WsEmpty(
                        key: const Key('template-version-empty'),
                        title: t(WorkshopAdminKeys.noItems),
                      )
                    else
                      for (var g = 0; g < groups.length; g++) ...[
                        if (g > 0) const SizedBox(height: 16),
                        WsSurface(
                          key: Key('template-version-category-$g'),
                          header: WsSectionHeader(title: groups[g].name),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < groups[g].items.length; i++) ...[
                                if (i > 0) ...[
                                  const SizedBox(height: 12),
                                  const Divider(
                                    height: 1,
                                    color: WsPalette.border,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                _VersionItemRow(item: groups[g].items[i]),
                              ],
                            ],
                          ),
                        ),
                      ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _VersionHeader extends StatelessWidget {
  const _VersionHeader({
    required this.title,
    required this.versionNo,
    required this.statusPill,
    required this.publishedAt,
    required this.activeLang,
    required this.onBack,
    required this.onSwitchLang,
  });

  final String title;
  final int? versionNo;
  final Widget? statusPill;
  final String publishedAt;
  final String activeLang;
  final VoidCallback onBack;
  final ValueChanged<String> onSwitchLang;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            WsIconButton(
              key: const Key('template-version-back'),
              icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
              semanticLabel: t(WorkshopAdminKeys.commonBack),
              onPressed: onBack,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: type.page.copyWith(color: WsPalette.ink)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (versionNo != null)
                        WsLtrText(
                          'v$versionNo',
                          style: type.meta.copyWith(
                            color: WsPalette.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ?statusPill,
                      if (publishedAt.isNotEmpty)
                        Tooltip(
                          message: wsRelativeTime(
                            DateTime.tryParse(publishedAt),
                            minutes: t(WorkshopAdminKeys.dashAgoMinutes),
                            hours: t(WorkshopAdminKeys.dashAgoHours),
                            days: t(WorkshopAdminKeys.dashAgoDays),
                          ),
                          child: Text(
                            wsYmmmDate(
                              context,
                              WorkshopClock.wallTime(publishedAt),
                            ),
                            style: type.meta.copyWith(color: WsPalette.muted),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          children: [
            _LangChip(
              key: const Key('template-version-lang-en'),
              label: 'EN',
              selected: activeLang != 'ar',
              onTap: () => onSwitchLang('en'),
            ),
            _LangChip(
              key: const Key('template-version-lang-ar'),
              label: 'AR',
              selected: activeLang == 'ar',
              onTap: () => onSwitchLang('ar'),
            ),
          ],
        ),
      ],
    );
  }
}

class _LangChip extends StatelessWidget {
  const _LangChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(WsShape.pill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? WsPalette.accent : WsPalette.card,
            borderRadius: BorderRadius.circular(WsShape.pill),
            border: Border.all(
              color: selected ? WsPalette.accent : WsPalette.border,
            ),
          ),
          child: Text(
            label,
            style: context.wsType.meta.copyWith(
              color: selected ? WsPalette.onAccent : WsPalette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionItemRow extends ConsumerWidget {
  const _VersionItemRow({required this.item});

  final TemplateItemView item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final reasons = ref.watch(reasonsProvider).asData?.value;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    final rawSeverity = item.severityPolicy.trim();
    final severityText = rawSeverity.isEmpty || rawSeverity == '{}'
        ? ''
        : humanizeReferenceCode(rawSeverity);
    final noteText = _formatRequirement(t, item.noteRequirement);
    final evidenceText = _formatRequirement(
      t,
      item.evidenceRequirement,
      minPhotos: item.minPhotos,
    );
    final reasonLabels = [
      for (final code in item.reasonCodes)
        _reasonLabel(reasons, code, isAr: isAr),
    ].where((s) => s.isNotEmpty).toList(growable: false);

    return Column(
      key: Key('template-version-item-${item.masterItemVersionId}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              item.label,
              style: type.cardTitle.copyWith(color: WsPalette.ink),
            ),
            if (item.stableCode.isNotEmpty)
              WsLtrText(
                item.stableCode,
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            WsLtrText(
              'v${item.versionNo}',
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ],
        ),
        if (item.instruction.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            item.instruction,
            style: type.body.copyWith(color: WsPalette.ink),
          ),
        ],
        if (item.resultOptions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in item.resultOptions)
                WsPill(label: humanizeReferenceCode(opt), tone: WsTone.neutral),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            if (severityText.isNotEmpty)
              Text(
                '${t(WorkshopAdminKeys.templatesSeverity)}: $severityText',
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            if (noteText.isNotEmpty)
              Text(
                '${t(WorkshopAdminKeys.templatesNote)}: $noteText',
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            if (evidenceText.isNotEmpty)
              Text(
                '${t(WorkshopAdminKeys.templatesEvidence)}: $evidenceText',
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            if (reasonLabels.isNotEmpty)
              Text(
                '${t(WorkshopAdminKeys.templatesReasons)}: ${reasonLabels.join(', ')}',
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            if (item.equipmentIds.isNotEmpty)
              Text(
                '${t(WorkshopAdminKeys.templatesEquipment)}: ${wsLtr('${item.equipmentIds.length}')}',
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
          ],
        ),
        if ((item.guideImageId ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          _GuideImageThumb(imageId: item.guideImageId!),
        ],
      ],
    );
  }
}

String _formatRequirement(UiStrings t, String raw, {int minPhotos = 0}) {
  switch (raw.trim().toUpperCase()) {
    case '':
    case 'NONE':
      return '';
    case 'REQUIRED':
      if (minPhotos > 0) {
        return t(WorkshopAdminKeys.templatesRequirementMinPhotos)
            .replaceAll('{count}', wsLtr('$minPhotos'));
      }
      return t(WorkshopAdminKeys.templatesRequirementRequired);
    case 'OPTIONAL':
      return t(WorkshopAdminKeys.templatesRequirementOptional);
    default:
      return humanizeReferenceCode(raw);
  }
}

String _reasonLabel(
  List<Reason>? catalog,
  String code, {
  required bool isAr,
}) {
  if (catalog != null) {
    for (final r in catalog) {
      if (r.code == code) {
        final label = isAr && r.labelAr.trim().isNotEmpty
            ? r.labelAr.trim()
            : r.labelEn.trim();
        if (label.isNotEmpty) return label;
      }
    }
  }
  return humanizeReferenceCode(code);
}

class _GuideImageThumb extends ConsumerWidget {
  const _GuideImageThumb({required this.imageId});

  final String imageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<int>>(
      future: ref.read(adminApiProvider).guideImageBytes(imageId),
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.isEmpty) {
          return const SizedBox.shrink();
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            Uint8List.fromList(snap.data!),
            width: 96,
            height: 72,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}

List<({String name, List<TemplateItemView> items})> _groupByCategory(
  TemplateVersionView version,
) {
  final byId = <String, List<TemplateItemView>>{};
  for (final item in version.items) {
    final key = item.categoryId.isNotEmpty ? item.categoryId : item.categoryLabel;
    byId.putIfAbsent(key, () => <TemplateItemView>[]).add(item);
  }

  final out = <({String name, List<TemplateItemView> items})>[];
  final usedKeys = <String>{};
  final sortedCats = [...version.categories]
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  for (final cat in sortedCats) {
    if (!cat.included) continue;
    final items = byId[cat.categoryId] ?? byId[cat.name];
    if (items != null && items.isNotEmpty) {
      usedKeys.add(cat.categoryId);
      usedKeys.add(cat.name);
      out.add((name: cat.name, items: items));
    }
  }

  for (final entry in byId.entries) {
    if (!usedKeys.contains(entry.key)) {
      final label = entry.value.first.categoryLabel.isNotEmpty
          ? entry.value.first.categoryLabel
          : '—';
      out.add((name: label, items: entry.value));
    }
  }
  return out;
}

({String label, WsTone tone}) _resolveStatus(
  UiStrings t,
  List<ReferenceRecord> records,
  String code,
) {
  final record = referenceRecordFor(records, code);
  if (record != null) {
    final label =
        referenceLabelFor(record, strings: t) ??
        humanizeReferenceCode(record.code);
    return (label: label, tone: wsToneFromString(record.tone));
  }
  return (label: humanizeReferenceCode(code), tone: WsTone.neutral);
}
