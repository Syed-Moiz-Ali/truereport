import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'language_failures.dart';

/// Opens the Add-language sheet and returns the created/reactivated language.
///
/// The sheet owns the POST so a 409 can keep the chosen language on screen;
/// the calling page only invalidates providers and shows confirmation.
Future<PlatformLanguage?> showAddLanguageSheet(BuildContext context) {
  return showModalBottomSheet<PlatformLanguage>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
        ),
        child: const AddLanguageSheet(),
      ),
    ),
  );
}

/// Adds a language from the curated catalog so the admin never has to invent a
/// language tag or know whether it reads right-to-left.
class AddLanguageSheet extends ConsumerStatefulWidget {
  const AddLanguageSheet({super.key});

  @override
  ConsumerState<AddLanguageSheet> createState() => _AddLanguageSheetState();
}

class _AddLanguageSheetState extends ConsumerState<AddLanguageSheet> {
  final TextEditingController _searchController = TextEditingController();
  LanguageCatalogEntry? _selected;
  String? _serverError;
  bool _busy = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final choice = _selected;
    if (_busy || choice == null) return;
    setState(() => _serverError = null);
    final strings = ref.read(uiStringsProvider);
    setState(() => _busy = true);
    try {
      final created = await ref
          .read(platformConfigActionsProvider)
          .createLanguage(
            code: choice.code,
            nativeName: choice.displayName,
            direction: choice.direction,
          );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (error) {
      if (!mounted) return;
      setState(() => _serverError = languageCreateErrorText(strings, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<LanguageCatalogEntry> _filter(
    List<LanguageCatalogEntry> entries,
    String query,
  ) {
    final needle = query.trim().toLowerCase();
    return entries
        .where((entry) => !entry.added)
        .where((entry) {
          if (needle.isEmpty) return true;
          return entry.code.toLowerCase().contains(needle) ||
              entry.name.toLowerCase().contains(needle) ||
              entry.nativeName.toLowerCase().contains(needle);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final catalog = ref.watch(languageCatalogProvider);
    final choice = _selected;
    final type = context.ptType;

    return PtSheet(
      title: strings(PlatformAdminKeys.languagesAddButton),
      trailing: IconButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        icon: const Icon(Icons.close_rounded, color: PtPalette.muted),
        tooltip: strings(CommonKeys.buttonClose),
      ),
      child: Flexible(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              PtField(
                key: const Key('add-language-search'),
                controller: _searchController,
                label: strings(PlatformAdminKeys.languagesAddSearch),
                hintText: strings(PlatformAdminKeys.languagesAddSearchHint),
                suffixIcon: const Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: PtPalette.muted,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: 160,
                  maxHeight: 260,
                ),
                child: PtSurface(
                  padding: EdgeInsets.zero,
                  child: catalog.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PtSkeleton(height: 44),
                          SizedBox(height: 8),
                          PtSkeleton(height: 44),
                          SizedBox(height: 8),
                          PtSkeleton(height: 44),
                        ],
                      ),
                    ),
                    error: (error, _) => Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        languageCreateErrorText(strings, error),
                        style: type.meta.copyWith(color: PtPalette.danger),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    data: (entries) {
                      final results = _filter(entries, _searchController.text);
                      if (results.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            strings(PlatformAdminKeys.languagesAddSearchEmpty),
                            style: type.meta,
                            textAlign: TextAlign.center,
                          ),
                        );
                      }
                      return ListView.separated(
                        key: const Key('add-language-results'),
                        shrinkWrap: true,
                        itemCount: results.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: PtPalette.border),
                        itemBuilder: (context, index) => _CatalogRow(
                          entry: results[index],
                          selected: results[index].code == choice?.code,
                          directionLabel: strings(
                            results[index].isRtl
                                ? PlatformAdminKeys.labelDirectionRtl
                                : PlatformAdminKeys.labelDirectionLtr,
                          ),
                          onTap: () =>
                              setState(() => _selected = results[index]),
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (choice != null) ...[
                const SizedBox(height: 12),
                _SelectionSummary(entry: choice),
              ],
              if (_serverError != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: PtBanner(
                    key: const Key('add-language-error'),
                    tone: PtTone.danger,
                    message: _serverError!,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  PtButton(
                    key: const Key('add-language-cancel'),
                    label: strings(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  PtButton(
                    key: const Key('add-language-submit'),
                    label: strings(PlatformAdminKeys.languagesAddSubmit),
                    variant: PtButtonVariant.primary,
                    busy: _busy,
                    onPressed: choice == null ? null : _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogRow extends StatelessWidget {
  const _CatalogRow({
    required this.entry,
    required this.selected,
    required this.directionLabel,
    required this.onTap,
  });

  final LanguageCatalogEntry entry;
  final bool selected;
  final String directionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Material(
      color: selected ? PtPalette.accentSoft : PtPalette.card,
      child: InkWell(
        key: Key('add-language-option-${entry.code}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PtRow.desktop),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.displayName,
                        style: type.cardTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              entry.name,
                              style: type.meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              entry.code,
                              style: type.micro.copyWith(
                                color: PtPalette.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                PtPill(
                  label: directionLabel,
                  tone: PtTone.neutral,
                  showDot: false,
                ),
                if (selected) ...[
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: PtPalette.accent,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionSummary extends ConsumerWidget {
  const _SelectionSummary({required this.entry});

  final LanguageCatalogEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    return PtSurface(
      key: const Key('add-language-summary'),
      tone: PtSurfaceTone.sunken,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    entry.displayName,
                    style: type.body.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    entry.code,
                    style: type.meta,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            entry.isRtl
                ? Icons.format_textdirection_r_to_l
                : Icons.format_textdirection_l_to_r,
            size: 16,
            color: PtPalette.muted,
          ),
          const SizedBox(width: 6),
          Text(
            strings(
              entry.isRtl
                  ? PlatformAdminKeys.labelDirectionRtl
                  : PlatformAdminKeys.labelDirectionLtr,
            ),
            style: type.meta,
          ),
        ],
      ),
    );
  }
}
