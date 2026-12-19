import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../checklist/checklist_chrome.dart';
import '../checklist/checklist_status.dart';
import '../localization/inline_translation_models.dart';
import '../localization/inline_translation_tabs.dart';
import '../localization/translation_issue_dialog.dart';
import '../localization/translation_row_badge.dart';

/// Checklist categories index (`/checklist/categories`) built from Control Room
/// primitives inside [PtShell].
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  bool _busy = false;

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveFailure(UiStrings strings, Object error) async {
    if (error is AppFailure && error.code == 'TRANSLATION_REVIEW_REQUIRED') {
      await showTranslationIssuesDialog(context, error);
      return;
    }
    _toast(strings(CommonKeys.stateError));
  }

  Future<void> _openCategorySheet(
    UiStrings strings, [
    PlatformCategory? category,
  ]) async {
    final saved = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryFormSheet(
        strings: strings,
        category: category,
        draft: category?.draft,
        onSave: (draft) async {
          await ref
              .read(platformConfigActionsProvider)
              .saveCategory(
                id: category?.id,
                code: draft.code,
                name: draft.name,
                sortOrder: draft.order,
                active: true,
                translations: draft.translations,
              );
          ref.invalidate(categoriesProvider);
        },
        onError: (error) => _saveFailure(strings, error),
      ),
    );
    if (saved == true && mounted) {
      _toast(strings(CommonKeys.buttonSave));
    }
  }

  Future<void> _retire(UiStrings strings, PlatformCategory category) async {
    final confirmed = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => PtSheet(
        key: const Key('category-retire-sheet'),
        title: strings(PlatformAdminKeys.dialogCategoryRetireTitle),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings(PlatformAdminKeys.dialogRetireConfirm),
              style: sheetContext.ptType.body,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  key: const Key('category-retire-cancel'),
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(sheetContext).pop(false),
                ),
                const SizedBox(width: 10),
                PtButton(
                  key: const Key('category-retire-confirm'),
                  label: strings(PlatformAdminKeys.buttonRetire),
                  variant: PtButtonVariant.danger,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(platformConfigActionsProvider).retireCategory(category.id);
      ref.invalidate(categoriesProvider);
    } catch (_) {
      _toast(strings(CommonKeys.stateError));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _activate(UiStrings strings, PlatformCategory category) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(platformConfigActionsProvider)
          .saveCategory(
            id: category.id,
            code: category.code,
            name: category.draft?.name ?? category.nameEn,
            sortOrder: category.draft?.sortOrder ?? category.sortOrder,
            active: true,
          );
      ref.invalidate(categoriesProvider);
    } catch (error) {
      if (mounted) await _saveFailure(strings, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final statusCatalog =
        ref.watch(statusesProvider('checklist')).value ??
        const <ReferenceRecord>[];
    final languageCode = Localizations.localeOf(context).languageCode;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final bottomPad = isDesktop ? 32.0 : 96.0;

    final subtitle = categoriesAsync.maybeWhen(
      data: (categories) => _categoriesSubtitle(strings, categories),
      orElse: () => '',
    );

    final content = SingleChildScrollView(
      padding: context.ptGutterInsets.add(
        EdgeInsets.only(top: 24, bottom: bottomPad),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChecklistPageHeader(
            title: strings(PlatformAdminKeys.tabChecklistCategories),
            subtitle: subtitle,
            primaryAction: isDesktop
                ? PtButton(
                    key: const Key('categories-add-btn'),
                    label: strings(PlatformAdminKeys.buttonCategoryAdd),
                    icon: Icons.add_rounded,
                    onPressed: () => _openCategorySheet(strings),
                  )
                : null,
          ),
          const SizedBox(height: 16),
          const ChecklistTabBar(currentRoute: '/checklist/categories'),
          const SizedBox(height: 16),
          categoriesAsync.when(
            loading: () => const _CategoriesLoadingView(),
            error: (_, _) => PtError(
              key: const Key('categories-error'),
              message: strings(CommonKeys.stateError),
              retryLabel: strings(CommonKeys.buttonRetry),
              onRetry: () => ref.invalidate(categoriesProvider),
            ),
            data: (categories) {
              if (categories.isEmpty) {
                return PtEmpty(
                  key: const Key('categories-empty'),
                  icon: Icons.category_outlined,
                  title: strings(
                    PlatformAdminKeys.checklistCategoriesEmptyTitle,
                  ),
                  message: strings(
                    PlatformAdminKeys.checklistCategoriesEmptyBody,
                  ),
                  action: isDesktop
                      ? PtButton(
                          key: const Key('categories-empty-add-btn'),
                          label: strings(PlatformAdminKeys.buttonCategoryAdd),
                          icon: Icons.add_rounded,
                          onPressed: () => _openCategorySheet(strings),
                        )
                      : null,
                );
              }

              return PtSurface(
                key: const Key('categories-list'),
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < categories.length; i++) ...[
                      if (i > 0)
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: PtPalette.border,
                        ),
                      _CategoryRow(
                        strings: strings,
                        category: categories[i],
                        languageCode: languageCode,
                        statusCatalog: statusCatalog,
                        busy: _busy,
                        onEdit: () =>
                            _openCategorySheet(strings, categories[i]),
                        onRetire: () => _retire(strings, categories[i]),
                        onActivate: () => _activate(strings, categories[i]),
                        onViewItems: () => _navigate(
                          '/checklist/items?category=${categories[i].id}',
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );

    if (widget.embedded) return content;
    return PtPageFrame(
      floatingAction: isDesktop
          ? null
          : PtFloatingAction(
              key: const Key('categories-add-btn'),
              label: strings(PlatformAdminKeys.buttonCategoryAdd),
              icon: Icons.add_rounded,
              onPressed: () => _openCategorySheet(strings),
            ),
      child: content,
    );
  }
}

class _CategoryRow extends ConsumerWidget {
  const _CategoryRow({
    required this.strings,
    required this.category,
    required this.languageCode,
    required this.statusCatalog,
    required this.busy,
    required this.onEdit,
    required this.onRetire,
    required this.onActivate,
    required this.onViewItems,
  });

  final UiStrings strings;
  final PlatformCategory category;
  final String languageCode;
  final List<ReferenceRecord> statusCatalog;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onRetire;
  final VoidCallback onActivate;
  final VoidCallback onViewItems;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;
    final statusCode = category.status.isNotEmpty
        ? category.status
        : (category.active ? 'ACTIVE' : 'RETIRED');
    final statusRecord = referenceRecordForStatus(statusCatalog, statusCode);
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        checklistStatusLabel(ref, statusCode);
    final statusTone = ptToneFromString(statusRecord?.tone);
    final canRetire = category.active && category.draft == null;
    final countLabel = strings(PlatformAdminKeys.checklistCategoriesItemCount, {
      'count': '${category.itemCount}',
    });

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(category.nameFor(languageCode), style: type.cardTitle),
        const SizedBox(height: 2),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            category.code,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.micro,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PtPill(label: statusLabel, tone: statusTone),
            PtPill(label: countLabel, showDot: false),
            if (category.isTenantOwned)
              PtPill(
                key: Key('category-tenant-${category.code}'),
                label: strings(PlatformAdminKeys.activityEntityWorkshop),
                tone: PtTone.info,
                showDot: false,
              ),
            if (category.draft != null)
              PtPill(label: checklistStatusLabel(ref, 'DRAFT')),
            TranslationRowBadge(
              strings: strings,
              translations: category.translations,
              fields: const <String>['name'],
            ),
          ],
        ),
      ],
    );

    final actions = Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PtIconButton(
          key: Key('category-items-${category.id}'),
          icon: Icons.visibility_outlined,
          semanticLabel: strings(
            PlatformAdminKeys.checklistCategoriesButtonViewItems,
          ),
          onPressed: onViewItems,
        ),
        PtIconButton(
          key: Key('category-edit-${category.id}'),
          icon: Icons.edit_outlined,
          semanticLabel: strings(CommonKeys.buttonEdit),
          onPressed: busy ? null : onEdit,
        ),
        PtIconButton(
          key: Key('category-retire-${category.id}'),
          icon: canRetire
              ? Icons.block_outlined
              : Icons.check_circle_outline_rounded,
          semanticLabel: strings(
            canRetire
                ? PlatformAdminKeys.dialogCategoryRetireTitle
                : PlatformAdminKeys.buttonContentActivate,
          ),
          color: canRetire ? PtPalette.danger : PtPalette.accent,
          onPressed: busy ? null : (canRetire ? onRetire : onActivate),
        ),
      ],
    );

    if (!isWide) {
      return Padding(
        key: Key('category-row-${category.id}'),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            info,
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerEnd, child: actions),
          ],
        ),
      );
    }

    return Padding(
      key: Key('category-row-${category.id}'),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 20,
        vertical: 14,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: info),
          const SizedBox(width: 12),
          actions,
        ],
      ),
    );
  }
}

class _CategoryDraft {
  const _CategoryDraft({
    required this.code,
    required this.name,
    required this.order,
    this.translations = const <String, Map<String, String>>{},
  });

  final String code;
  final String name;
  final int order;
  final Map<String, Map<String, String>> translations;
}

class _CategoryFormSheet extends StatefulWidget {
  const _CategoryFormSheet({
    required this.strings,
    required this.onSave,
    required this.onError,
    this.category,
    this.draft,
  });

  final UiStrings strings;
  final PlatformCategory? category;
  final PlatformCategoryDraft? draft;
  final Future<void> Function(_CategoryDraft draft) onSave;
  final Future<void> Function(Object error) onError;

  @override
  State<_CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends State<_CategoryFormSheet> {
  late final TextEditingController _code;
  late final TextEditingController _name;
  late final TextEditingController _order;
  final _codeFocus = FocusNode();
  final _nameFocus = FocusNode();
  bool _busy = false;
  String? _codeError;
  String? _nameError;
  Map<String, Map<String, String>> _translations =
      const <String, Map<String, String>>{};

  @override
  void initState() {
    super.initState();
    _code = TextEditingController(text: widget.category?.code ?? '');
    _name = TextEditingController(
      text: widget.draft?.name ?? widget.category?.nameEn ?? '',
    );
    _order = TextEditingController(
      text: '${widget.draft?.sortOrder ?? widget.category?.sortOrder ?? 10}',
    );
    _translations =
        widget.draft?.translations ??
        widget.category?.translations ??
        const <String, Map<String, String>>{};
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _order.dispose();
    _codeFocus.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = widget.strings;
    final code = _code.text.trim();
    final name = _name.text.trim();
    final codeErr = code.isEmpty ? s(CommonKeys.validationRequiredField) : null;
    final nameErr = name.isEmpty ? s(CommonKeys.validationRequiredField) : null;
    setState(() {
      _codeError = codeErr;
      _nameError = nameErr;
    });
    if (codeErr != null) {
      _codeFocus.requestFocus();
      return;
    }
    if (nameErr != null) {
      _nameFocus.requestFocus();
      return;
    }
    if (_busy) return;

    setState(() => _busy = true);
    try {
      await widget.onSave(
        _CategoryDraft(
          code: code,
          name: name,
          order: int.tryParse(_order.text.trim()) ?? 10,
          translations: _translations,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      await widget.onError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        child: PtSheet(
          key: const Key('category-form-sheet'),
          title: widget.category == null
              ? s(PlatformAdminKeys.buttonCategoryAdd)
              : s(CommonKeys.buttonEdit),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PtField(
                key: const Key('category-field-code'),
                label: '${s(PlatformAdminKeys.fieldCategoryCode)} *',
                controller: _code,
                focusNode: _codeFocus,
                errorText: _codeError,
                onChanged: (_) {
                  if (_codeError != null) setState(() => _codeError = null);
                },
              ),
              const SizedBox(height: 12),
              InlineTranslationTabs(
                key: const Key('category-translation-tabs'),
                entityType: 'CATEGORY',
                entityId: widget.draft?.id ?? widget.category?.id,
                initialTranslations: _translations,
                fields: [
                  TranslationFieldSpec(
                    field: 'name',
                    label: s(PlatformAdminKeys.reviewFieldName),
                    sourceText: _name.text.trim(),
                  ),
                ],
                onTranslationsChanged: (value) => _translations = value,
                sourceContent: PtField(
                  key: const Key('category-field-name'),
                  label: '${s(PlatformAdminKeys.fieldCategoryNameEn)} *',
                  controller: _name,
                  focusNode: _nameFocus,
                  errorText: _nameError,
                  onChanged: (_) => setState(() => _nameError = null),
                ),
              ),
              const SizedBox(height: 12),
              PtField(
                key: const Key('category-field-order'),
                label: s(PlatformAdminKeys.fieldCategoryOrder),
                controller: _order,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  PtButton(
                    key: const Key('category-sheet-cancel'),
                    label: s(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  PtButton(
                    key: const Key('category-sheet-save'),
                    label: s(CommonKeys.buttonSave),
                    busy: _busy,
                    onPressed: _busy ? null : _submit,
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

class _CategoriesLoadingView extends StatelessWidget {
  const _CategoriesLoadingView();

  @override
  Widget build(BuildContext context) {
    return const PtSurface(
      key: Key('categories-loading'),
      padding: EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtSkeleton(height: 24),
          SizedBox(height: 14),
          PtSkeleton(height: 24),
          SizedBox(height: 14),
          PtSkeleton(height: 24),
        ],
      ),
    );
  }
}

String _categoriesSubtitle(
  UiStrings strings,
  List<PlatformCategory> categories,
) {
  final total = categories.length;
  final totalItems = categories.fold<int>(0, (acc, c) => acc + c.itemCount);
  final catLabel = strings(
    total == 1
        ? PlatformAdminKeys.checklistCategoriesCountOne
        : PlatformAdminKeys.checklistCategoriesCountMany,
    {'count': '$total'},
  );
  final itemLabel = strings(
    totalItems == 1
        ? PlatformAdminKeys.checklistItemsCountOne
        : PlatformAdminKeys.checklistItemsCountMany,
    {'count': '$totalItems'},
  );
  return '$catLabel · $itemLabel';
}
