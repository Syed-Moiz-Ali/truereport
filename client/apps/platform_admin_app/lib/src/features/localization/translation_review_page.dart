import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'translation_review_models.dart';
import 'translation_review_providers.dart';

/// The two translation scopes shown as tabs on the review desk.
enum ReviewScope {
  content(
    contentScopeType,
    PlatformAdminKeys.pageTranslationReviewScopeContent,
    'content',
  ),
  interfaceText(
    interfaceTextScopeType,
    PlatformAdminKeys.pageTranslationReviewScopeInterfaceText,
    'ui',
  );

  const ReviewScope(this.entityType, this.labelKey, this.slug);

  final String entityType;
  final UiMessageKey labelKey;

  /// URL value (`?scope=content|ui`).
  final String slug;

  static ReviewScope fromSlug(String? slug) {
    final normalized = (slug ?? '').trim().toLowerCase();
    for (final scope in values) {
      if (scope.slug == normalized) return scope;
    }
    return ReviewScope.content;
  }
}

/// Dynamic business content types (the old content scope).
// gate-allow: codes - backend wire values, not a UI taxonomy.
const List<String> _contentEntityTypes = <String>[
  'CATEGORY',
  'ITEM',
  'OPTION_SET',
  'OPTION_VALUE',
  'TEMPLATE',
  'DOCUMENT_TYPE',
  'ISSUE_FIELD',
];

const List<String> _uiEntityTypes = <String>[interfaceTextScopeType];

/// Queue page size; must match the API call in the queue provider.
const int _kReviewPageSize = 50;

const String _emptyBodyMark = '—';

/// Display direction for translated content: the body is in the target
/// language, so an Arabic string in an English UI still reads right-to-left.
TextDirection reviewDirection(String lang) {
  switch (lang.trim().toLowerCase()) {
    case 'ar':
    case 'he':
    case 'fa':
    case 'ur':
      return TextDirection.rtl;
    default:
      return TextDirection.ltr;
  }
}

/// Known desk columns, localized via `review.field.*` (W11.1). Anything
/// else falls back to the humanized column name below.
const Map<String, UiMessageKey> _reviewFieldKeys = {
  'label': PlatformAdminKeys.reviewFieldLabel,
  'instruction': PlatformAdminKeys.reviewFieldInstruction,
  'name': PlatformAdminKeys.reviewFieldName,
  'description': PlatformAdminKeys.reviewFieldDescription,
  'title': PlatformAdminKeys.reviewFieldTitle,
  'body': PlatformAdminKeys.reviewFieldBody,
  'note': PlatformAdminKeys.reviewFieldNote,
  'summary': PlatformAdminKeys.reviewFieldSummary,
};

/// `labelEn` → localized "Label", `helpEn` → `Help`, `name` → localized "Name".
///
/// The backend field is a column name with a locale suffix; an admin reads a
/// field, not a schema. The suffix is stripped only for display. Known
/// columns resolve through the bundle; unknown columns are humanized.
String reviewFieldLabel(UiStrings strings, String field) {
  var text = field.trim();
  if (text.length > 2) {
    final lower = text.toLowerCase();
    if (lower.endsWith('en') || lower.endsWith('ar')) {
      text = text.substring(0, text.length - 2);
    }
  }
  final base = text.replaceAll(RegExp(r'[_-]+'), '').toLowerCase();
  final known = _reviewFieldKeys[base];
  if (known != null) return strings(known);
  if (text.isEmpty) return field;
  final spaced = text.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  if (spaced.isEmpty) return field;
  return spaced[0].toUpperCase() + spaced.substring(1);
}

/// Bulk-approve button copy (QB-8): "{eligible} eligible, {skipped}
/// safety-critical skipped" via the additive
/// `bulkApproveCount[Ui]WithSkipped` keys. Falls back to the legacy
/// "Approve all {count}" copy when the bundle predates the new keys.
String bulkApproveCountLabel(
  UiStrings strings, {
  required bool uiText,
  required int eligible,
  required int skipped,
}) {
  if (skipped > 0) {
    final withSkipped = uiText
        ? PlatformAdminKeys.pageTranslationReviewBulkApproveCountUiWithSkipped
        : PlatformAdminKeys.pageTranslationReviewBulkApproveCountWithSkipped;
    if (strings.resolveFlatKey(withSkipped.key) != null) {
      return strings(withSkipped, <String, Object?>{
        'eligible': eligible,
        'skipped': skipped,
      });
    }
  }
  return strings(
    uiText
        ? PlatformAdminKeys.pageTranslationReviewBulkApproveCountUi
        : PlatformAdminKeys.pageTranslationReviewBulkApproveCount,
    <String, Object?>{'count': eligible},
  );
}

/// Wraps a language name in a first-strong isolate so an Arabic (or any RTL)
/// name does not scramble the order of a Latin sentence around it.
String _isolate(String value) => '\u2068$value\u2069';

/// Panel identity line: `"<Entity> · <Field> · <index> of <page total>"`,
/// using the same label helpers as the queue rows.
String _panelIdentityLine(
  UiStrings strings,
  List<ReferenceRecord>? types,
  TranslationReviewItem item,
  int position,
  int totalOnPage,
) {
  final isUiMessage = item.entityType == interfaceTextScopeType;
  final entity = isUiMessage
      ? strings(PlatformAdminKeys.pageTranslationReviewScopeInterfaceText)
      : referenceCodeLabel(strings, types, item.entityType);
  final field = isUiMessage
      ? item.entityId
      : reviewFieldLabel(strings, item.field);
  return strings(
    PlatformAdminKeys.translationReviewPanelIdentity,
    <String, Object?>{
      'entity': entity,
      'field': field,
      'index': position,
      'total': totalOnPage,
    },
  );
}

/// Maps an API failure to user copy (server message key first, then detail,
/// then the generic error).
String _failureCopyText(UiStrings strings, Object error) {
  if (error is AppFailure) {
    final byKey = strings.resolveFlatKey(error.messageKey) ?? '';
    if (byKey.isNotEmpty) return byKey;
    if ((error.detail ?? '').isNotEmpty) return error.detail!;
  }
  return strings(CommonKeys.errorGeneric);
}

/// A row can be acted on unless it is already approved. This governs the
/// panel decisions and shortcuts: safety-critical rows stay individually
/// approvable from the panel.
bool _isActionable(TranslationReviewItem item) =>
    item.status != TranslationReviewState.reviewed;

/// Safety gate (W7c): safety-critical rows are never bulk-selected — no
/// checkbox, excluded from select-all and from the approve-selected payload.
/// They are approved one by one from the panel instead.
bool _isBulkSelectable(TranslationReviewItem item) =>
    _isActionable(item) && !item.safetyCritical;

String _stateFromParam(String? raw) {
  final normalized = (raw ?? '').trim().toUpperCase();
  return TranslationReviewState.filters.contains(normalized)
      ? normalized
      : TranslationReviewState.pending;
}

int _pageFromParam(String? raw) {
  final parsed = int.tryParse((raw ?? '').trim());
  return parsed == null || parsed < 0 ? 0 : parsed;
}

String? _cleanParam(String? raw) {
  final trimmed = (raw ?? '').trim();
  return trimmed.isEmpty ? null : trimmed;
}

String? _entityFromParam(String? raw, ReviewScope scope) {
  if (scope == ReviewScope.interfaceText) return null;
  final normalized = (raw ?? '').trim().toUpperCase();
  return _contentEntityTypes.contains(normalized) ? normalized : null;
}

/// Translation review desk at `/configuration/translations`.
///
/// URL-backed (`?lang=&scope=&state=&entity=&page=&item=`): the route query
/// seeds the desk, every change is written back with `context.replace`, and
/// external URL changes (deep links, back/forward delivery) re-seed local
/// state through `didUpdateWidget`. Unknown values fall back to the first
/// served option, never to an empty queue. All decisions still go through
/// [translationReviewActionsProvider] / the platform config API exactly as
/// before the Control Room rebuild.
class TranslationReviewPage extends ConsumerStatefulWidget {
  const TranslationReviewPage({
    super.key,
    this.initialLanguage,
    this.initialScope,
    this.initialState,
    this.initialEntity,
    this.initialPage,
    this.initialItem,
  });

  final String? initialLanguage;
  final String? initialScope;
  final String? initialState;
  final String? initialEntity;
  final String? initialPage;
  final String? initialItem;

  @override
  ConsumerState<TranslationReviewPage> createState() =>
      _TranslationReviewPageState();
}

class _TranslationReviewPageState extends ConsumerState<TranslationReviewPage> {
  ReviewScope _scope = ReviewScope.content;
  String _stateFilter = TranslationReviewState.pending;
  String? _entityType;
  int _page = 0;
  String? _selectedId;
  String? _busyId;
  bool _bulkBusy = false;
  bool _generatingTranslations = false;
  bool _selectionBusy = false;
  final Set<String> _selectedIds = <String>{};
  String? _lastKnownLang;
  String? _reconciledItemId;
  String? _reconciledPageKey;

  @override
  void initState() {
    super.initState();
    _scope = ReviewScope.fromSlug(widget.initialScope);
    _stateFilter = _stateFromParam(widget.initialState);
    _entityType = _entityFromParam(widget.initialEntity, _scope);
    _page = _pageFromParam(widget.initialPage);
    _selectedId = _cleanParam(widget.initialItem);
    _lastKnownLang = _cleanParam(widget.initialLanguage);
    final language = _lastKnownLang;
    final state = _stateFilter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (language != null) {
        ref.read(translationReviewLanguageProvider.notifier).select(language);
      }
      ref.read(translationReviewStateProvider.notifier).select(state);
    });
  }

  @override
  void didUpdateWidget(covariant TranslationReviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    final nextScope = ReviewScope.fromSlug(widget.initialScope);
    final scopeChanged =
        ReviewScope.fromSlug(oldWidget.initialScope) != nextScope;
    if (scopeChanged) {
      _scope = nextScope;
    }

    final nextState = _stateFromParam(widget.initialState);
    if (_stateFromParam(oldWidget.initialState) != nextState) {
      _stateFilter = nextState;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(translationReviewStateProvider.notifier).select(nextState);
        }
      });
    }

    final nextEntity = _entityFromParam(widget.initialEntity, nextScope);
    if (scopeChanged ||
        _entityFromParam(oldWidget.initialEntity, _scope) != nextEntity) {
      _entityType = nextEntity;
    }

    final nextPage = _pageFromParam(widget.initialPage);
    if (_pageFromParam(oldWidget.initialPage) != nextPage) {
      _page = nextPage;
    }

    final nextItem = _cleanParam(widget.initialItem);
    if (_cleanParam(oldWidget.initialItem) != nextItem) {
      _selectedId = nextItem;
      _reconciledItemId = null;
    }

    final nextLanguage = _cleanParam(widget.initialLanguage);
    if (_cleanParam(oldWidget.initialLanguage) != nextLanguage &&
        nextLanguage != null &&
        nextLanguage != ref.read(translationReviewLanguageProvider)) {
      _lastKnownLang = nextLanguage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(translationReviewLanguageProvider.notifier)
              .select(nextLanguage);
        }
      });
    }
  }

  void _replaceUrl({String? langOverride}) {
    final lang =
        langOverride ??
        ref.read(translationReviewLanguageProvider) ??
        _lastKnownLang;
    final params = <String, String>{
      if (lang != null && lang.isNotEmpty) 'lang': lang,
      if (_scope == ReviewScope.interfaceText) 'scope': _scope.slug,
      if (_stateFilter != TranslationReviewState.pending) 'state': _stateFilter,
      'entity': ?_entityType,
      if (_page > 0) 'page': '$_page',
      'item': ?_selectedId,
    };
    final target = Uri(
      path: '/configuration/translations',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
    try {
      context.replace(target);
    } catch (_) {}
  }

  void _resolveLanguage(List<PlatformLanguage> languages) {
    final codes = languages.map((item) => item.code).toSet();
    final current = ref.read(translationReviewLanguageProvider);
    if (current != null && codes.contains(current)) {
      _lastKnownLang = current;
      return;
    }
    final active = ref.read(uiMessageControllerProvider).activeLanguage;
    final pick = languages.any((item) => item.code == active)
        ? active
        : (languages.isEmpty ? 'en' : languages.first.code);
    if (current == pick) {
      _lastKnownLang = pick;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(translationReviewLanguageProvider) != pick) {
        ref.read(translationReviewLanguageProvider.notifier).select(pick);
        _lastKnownLang = pick;
        _replaceUrl(langOverride: pick);
      }
    });
  }

  void _refresh() {
    ref.invalidate(translationReviewLanguagesProvider);
    ref.invalidate(translationReviewQueueProvider);
    ref.invalidate(translationReviewSummaryProvider);
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: error ? PtPalette.danger : PtPalette.accent,
        content: Text(
          message,
          style: const TextStyle(color: PtPalette.onAccent),
        ),
      ),
    );
  }

  String _failureCopy(UiStrings strings, Object error) =>
      _failureCopyText(strings, error);

  String _stateLabel(UiStrings strings, String state) => switch (state) {
    TranslationReviewState.reviewed => strings(
      PlatformAdminKeys.pageTranslationReviewFilterReviewed,
    ),
    TranslationReviewState.stale => strings(
      PlatformAdminKeys.pageTranslationReviewFilterStale,
    ),
    _ => strings(PlatformAdminKeys.pageTranslationReviewFilterPending),
  };

  String _sourceText(TranslationReviewItem item) =>
      item.sourceText.isEmpty ? item.field : item.sourceText;

  List<String> get _actionEntityTypes {
    final entity = _entityType;
    if (entity != null) return <String>[entity];
    return _scope == ReviewScope.interfaceText
        ? _uiEntityTypes
        : _contentEntityTypes;
  }

  bool get _actionIsUiText {
    final types = _actionEntityTypes;
    return types.length == 1 && types.first == interfaceTextScopeType;
  }

  // ------------------------------------------------------------ URL handlers

  void _resetSelection() {
    _selectedId = null;
    _selectedIds.clear();
  }

  void _selectScope(ReviewScope scope) {
    if (_scope == scope) return;
    setState(() {
      _scope = scope;
      _entityType = null;
      _page = 0;
      _resetSelection();
      _stateFilter = TranslationReviewState.pending;
    });
    ref
        .read(translationReviewStateProvider.notifier)
        .select(TranslationReviewState.pending);
    _replaceUrl();
  }

  void _selectLanguage(String value) {
    if (value == _lastKnownLang) return;
    setState(() {
      _page = 0;
      _resetSelection();
    });
    _lastKnownLang = value;
    ref.read(translationReviewLanguageProvider.notifier).select(value);
    _replaceUrl(langOverride: value);
  }

  void _selectState(String value) {
    if (_stateFilter == value) return;
    setState(() {
      _stateFilter = value;
      _page = 0;
      _resetSelection();
    });
    ref.read(translationReviewStateProvider.notifier).select(value);
    _replaceUrl();
  }

  void _selectEntity(String? value) {
    if (_entityType == value) return;
    setState(() {
      _entityType = value;
      _page = 0;
      _resetSelection();
    });
    _replaceUrl();
  }

  void _clearFilters() {
    setState(() {
      _stateFilter = TranslationReviewState.pending;
      _entityType = null;
      _page = 0;
      _resetSelection();
    });
    ref
        .read(translationReviewStateProvider.notifier)
        .select(TranslationReviewState.pending);
    _replaceUrl();
  }

  void _selectPage(int page) {
    if (page < 0 || page == _page) return;
    setState(() {
      _page = page;
      _resetSelection();
    });
    _replaceUrl();
  }

  void _selectRow(String id) {
    if (_selectedId == id) return;
    setState(() => _selectedId = id);
    _replaceUrl();
  }

  void _toggleSelect(TranslationReviewItem item) {
    if (!_isBulkSelectable(item)) return;
    setState(() {
      if (!_selectedIds.add(item.id)) {
        _selectedIds.remove(item.id);
      }
    });
  }

  void _toggleSelectAll(List<TranslationReviewItem> items) {
    final selectable = items.where(_isBulkSelectable).toList(growable: false);
    setState(() {
      final allSelected =
          selectable.isNotEmpty &&
          selectable.every((item) => _selectedIds.contains(item.id));
      _selectedIds.clear();
      if (!allSelected) {
        _selectedIds.addAll(selectable.map((item) => item.id));
      }
    });
  }

  /// A deep-linked `?item=` that is not on the loaded page falls back to the
  /// first row (never an empty desk) and drops the stale param.
  void _scheduleItemReconcile(List<TranslationReviewItem> items) {
    final selected = _selectedId;
    if (selected == null || items.any((item) => item.id == selected)) return;
    if (_reconciledItemId == selected) return;
    _reconciledItemId = selected;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _selectedId != selected) return;
      setState(() => _selectedId = null);
      _replaceUrl();
    });
  }

  /// A deep-linked page past the end falls back to the last valid page.
  void _schedulePageReconcile(int stateTotal) {
    if (stateTotal <= 0 || _page == 0) return;
    if (_page * _kReviewPageSize < stateTotal) return;
    final key = '$_page/$stateTotal/${_scope.slug}/$_stateFilter/$_entityType';
    if (_reconciledPageKey == key) return;
    _reconciledPageKey = key;
    final lastPage = (stateTotal - 1) ~/ _kReviewPageSize;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _page = lastPage;
        _selectedId = null;
      });
      _replaceUrl();
    });
  }

  // ------------------------------------------------------------- decisions

  /// Runs one decision, then moves the desk to the next string so the
  /// reviewer keeps their place. Returns whether the decision succeeded.
  Future<bool> _review(
    TranslationReviewItem item,
    Future<TranslationReviewItem> Function(TranslationReviewActions actions)
    run, {
    required UiMessageKey successKey,
    List<TranslationReviewItem> siblings = const <TranslationReviewItem>[],
    int index = 0,
  }) async {
    final strings = ref.read(uiStringsProvider);
    setState(() => _busyId = item.id);
    try {
      await run(ref.read(translationReviewActionsProvider));
      if (!mounted) return false;
      _toast(strings(successKey));
      final next = siblings.length > index + 1 ? siblings[index + 1] : null;
      setState(() => _selectedId = next?.id);
      _replaceUrl();
      return true;
    } on Object catch (error) {
      if (!mounted) return false;
      _toast(_failureCopy(strings, error), error: true);
      return false;
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<bool> _approve(
    TranslationReviewItem item, {
    List<TranslationReviewItem> siblings = const <TranslationReviewItem>[],
    int index = 0,
  }) => _review(
    item,
    (actions) => actions.approve(item),
    successKey: PlatformAdminKeys.pageTranslationReviewToastApproved,
    siblings: siblings,
    index: index,
  );

  Future<bool> _edit(
    TranslationReviewItem item, {
    List<TranslationReviewItem> siblings = const <TranslationReviewItem>[],
    int index = 0,
  }) async {
    final strings = ref.read(uiStringsProvider);
    final result = await _showTextEntrySheet(
      context,
      title: strings(PlatformAdminKeys.pageTranslationReviewEditTitle),
      label: strings(PlatformAdminKeys.pageTranslationReviewEditBody),
      fieldKey: const Key('translation-review-edit-body'),
      initialText: item.body,
      sourceText: _sourceText(item),
      saveLabel: strings(CommonKeys.buttonSave),
      cancelLabel: strings(CommonKeys.buttonCancel),
      closeLabel: strings(CommonKeys.buttonClose),
    );
    if (result == null || result.trim().isEmpty || !mounted) return false;
    return _review(
      item,
      (actions) => actions.edit(item, result),
      successKey: PlatformAdminKeys.pageTranslationReviewToastSaved,
      siblings: siblings,
      index: index,
    );
  }

  Future<bool> _reject(
    TranslationReviewItem item, {
    List<TranslationReviewItem> siblings = const <TranslationReviewItem>[],
    int index = 0,
  }) async {
    final strings = ref.read(uiStringsProvider);
    final result = await _showRejectNoteSheet(
      context,
      title: strings(PlatformAdminKeys.pageTranslationReviewRejectTitle),
      label: strings(PlatformAdminKeys.pageTranslationReviewRejectNote),
      saveLabel: strings(CommonKeys.buttonSave),
      cancelLabel: strings(CommonKeys.buttonCancel),
      closeLabel: strings(CommonKeys.buttonClose),
    );
    if (result == null || !mounted) return false;
    return _review(
      item,
      (actions) => actions.reject(item, result),
      successKey: PlatformAdminKeys.pageTranslationReviewToastRejected,
      siblings: siblings,
      index: index,
    );
  }

  Future<void> _bulkApprove(
    UiStrings strings,
    String lang,
    String languageName, {
    required int skipped,
  }) async {
    if (_bulkBusy) return;
    final entityTypes = _actionEntityTypes;
    final uiText = _actionIsUiText;
    setState(() => _bulkBusy = true);
    try {
      final preview = await ref
          .read(translationReviewActionsProvider)
          .bulkApprove(lang, dryRun: true, entityTypes: entityTypes);
      if (!mounted) return;
      if (preview.approved == 0) {
        _toast(
          strings(PlatformAdminKeys.pageTranslationReviewBulkApproveEmpty),
        );
        return;
      }
      final baseBody = strings(
        uiText
            ? PlatformAdminKeys.pageTranslationReviewBulkApproveBodyUi
            : PlatformAdminKeys.pageTranslationReviewBulkApproveBody,
        <String, Object?>{
          'count': preview.approved,
          'language': _isolate(languageName),
        },
      );
      final confirmed = await _showConfirmSheet(
        context,
        title: strings(PlatformAdminKeys.pageTranslationReviewBulkApproveTitle),
        body: skipped > 0
            ? '$baseBody\n\n${strings(PlatformAdminKeys.translationReviewBulkSkipped, <String, Object?>{'skipped': skipped})}'
            : baseBody,
        confirmLabel: strings(
          PlatformAdminKeys.pageTranslationReviewBulkApproveConfirm,
          <String, Object?>{'count': preview.approved},
        ),
        confirmKey: const Key('translation-review-bulk-approve-confirm'),
        cancelLabel: strings(CommonKeys.buttonCancel),
        closeLabel: strings(CommonKeys.buttonClose),
      );
      if (confirmed != true || !mounted) return;
      final result = await ref
          .read(translationReviewActionsProvider)
          .bulkApprove(lang, entityTypes: entityTypes);
      if (!mounted) return;
      _toast(
        strings(
          uiText
              ? PlatformAdminKeys.pageTranslationReviewBulkApproveToastUi
              : PlatformAdminKeys.pageTranslationReviewBulkApproveToast,
          <String, Object?>{'count': result.approved},
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      _toast(_failureCopy(strings, error), error: true);
    } finally {
      if (mounted) setState(() => _bulkBusy = false);
    }
  }

  Future<void> _approveSelected(
    UiStrings strings,
    String lang,
    String languageName,
    List<TranslationReviewItem> items,
  ) async {
    if (_selectionBusy) return;
    final selected = items
        .where(
          (item) => _selectedIds.contains(item.id) && _isBulkSelectable(item),
        )
        .toList(growable: false);
    if (selected.isEmpty) return;
    final uiText = _actionIsUiText;
    setState(() => _selectionBusy = true);
    try {
      final confirmed = await _showConfirmSheet(
        context,
        title: strings(
          PlatformAdminKeys.pageTranslationReviewApproveSelectedTitle,
        ),
        body: strings(
          uiText
              ? PlatformAdminKeys.pageTranslationReviewApproveSelectedBodyUi
              : PlatformAdminKeys.pageTranslationReviewApproveSelectedBody,
          <String, Object?>{
            'count': selected.length,
            'language': _isolate(languageName),
          },
        ),
        confirmLabel: strings(
          PlatformAdminKeys.pageTranslationReviewApproveSelectedConfirm,
          <String, Object?>{'count': selected.length},
        ),
        confirmKey: const Key('translation-review-approve-selected-confirm'),
        cancelLabel: strings(CommonKeys.buttonCancel),
        closeLabel: strings(CommonKeys.buttonClose),
      );
      if (confirmed != true || !mounted) return;
      final result = await ref
          .read(translationReviewActionsProvider)
          .approveSelected(lang, selected);
      if (!mounted) return;
      setState(() => _selectedIds.clear());
      _toast(
        strings(
          PlatformAdminKeys.pageTranslationReviewApproveSelectedToast,
          <String, Object?>{'count': result.approved},
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      _toast(_failureCopy(strings, error), error: true);
    } finally {
      if (mounted) setState(() => _selectionBusy = false);
    }
  }

  Future<void> _generateTranslations(
    UiStrings strings,
    String lang,
    String languageName,
  ) async {
    if (_generatingTranslations) return;
    final entityTypes = _actionEntityTypes;
    final uiText = _actionIsUiText;
    setState(() => _generatingTranslations = true);
    try {
      final api = ref.read(platformConfigApiProvider);
      final preview = await api.backfillContent(
        lang: lang,
        dryRun: true,
        entityTypes: entityTypes,
      );
      if (!mounted) return;
      if (preview.enqueued == 0) {
        _toast(strings(PlatformAdminKeys.pageTranslationReviewGenerateEmpty));
        return;
      }
      final confirmed = await _showConfirmSheet(
        context,
        title: strings(
          uiText
              ? PlatformAdminKeys.pageTranslationReviewGenerateTitleUi
              : PlatformAdminKeys.pageTranslationReviewGenerateTitle,
        ),
        body: strings(
          uiText
              ? PlatformAdminKeys.pageTranslationReviewGenerateBodyUi
              : PlatformAdminKeys.pageTranslationReviewGenerateBody,
          <String, Object?>{
            'count': preview.enqueued,
            'language': _isolate(languageName),
          },
        ),
        confirmLabel: strings(
          PlatformAdminKeys.pageTranslationReviewGenerateConfirm,
          <String, Object?>{'count': preview.enqueued},
        ),
        confirmKey: const Key('translation-review-generate-confirm'),
        cancelLabel: strings(CommonKeys.buttonCancel),
        closeLabel: strings(CommonKeys.buttonClose),
      );
      if (confirmed != true || !mounted) return;
      final result = await api.backfillContent(
        lang: lang,
        entityTypes: entityTypes,
      );
      if (!mounted) return;
      _toast(
        strings(
          uiText
              ? PlatformAdminKeys.pageTranslationReviewGenerateToastUi
              : PlatformAdminKeys.pageTranslationReviewGenerateToast,
          <String, Object?>{'count': result.enqueued},
        ),
      );
      ref.invalidate(translationReviewQueueProvider);
      ref.invalidate(translationReviewSummaryProvider);
      // The worker runs on a short schedule; refresh once so the first rows
      // appear without the admin pressing Refresh.
      Future<void>.delayed(const Duration(seconds: 8), () {
        if (!mounted) return;
        ref.invalidate(translationReviewQueueProvider);
        ref.invalidate(translationReviewSummaryProvider);
      });
    } on Object catch (error) {
      if (!mounted) return;
      _toast(_failureCopy(strings, error), error: true);
    } finally {
      if (mounted) setState(() => _generatingTranslations = false);
    }
  }

  Future<void> _openPanelSheet(
    TranslationReviewItem item,
    List<TranslationReviewItem> siblings,
    int index,
    UiStrings strings,
    List<ReferenceRecord>? types,
  ) async {
    await showPtModal<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
          ),
          child: _PanelSheetContent(
            strings: strings,
            item: item,
            siblings: siblings,
            index: index,
            types: types,
            title: _panelIdentityLine(
              strings,
              types,
              item,
              index + 1,
              siblings.length,
            ),
            closeLabel: strings(CommonKeys.buttonClose),
            onApprove: () => _approve(item, siblings: siblings, index: index),
            onEdit: () => _edit(item, siblings: siblings, index: index),
            onReject: () => _reject(item, siblings: siblings, index: index),
          ),
        ),
      ),
    );
  }

  void _onRowTap(
    TranslationReviewItem item,
    List<TranslationReviewItem> siblings,
    int index,
    UiStrings strings,
    List<ReferenceRecord>? types,
  ) {
    _selectRow(item.id);
    if (MediaQuery.sizeOf(context).width < 1200) {
      _openPanelSheet(item, siblings, index, strings, types);
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final languagesAsync = ref.watch(translationReviewLanguagesProvider);
    final types = ref.watch(enumsProvider(contentTypeEnum)).value;

    if (languagesAsync.isLoading && !languagesAsync.hasValue) {
      return PtShell(
        currentRoute: '/configuration/translations',
        child: Padding(
          padding: context.ptGutterInsets.add(const EdgeInsets.only(top: 24)),
          child: const _DeskSkeleton(),
        ),
      );
    }
    if (languagesAsync.hasError && !languagesAsync.hasValue) {
      return PtShell(
        currentRoute: '/configuration/translations',
        child: Padding(
          padding: context.ptGutterInsets.add(const EdgeInsets.only(top: 24)),
          child: PtError(
            key: const Key('translation-review-languages-error'),
            message: _failureCopy(strings, languagesAsync.error!),
            retryLabel: strings(CommonKeys.buttonRetry),
            onRetry: _refresh,
          ),
        ),
      );
    }

    final languages =
        languagesAsync.asData?.value ?? const <PlatformLanguage>[];
    _resolveLanguage(languages);
    final codes = languages.map((item) => item.code).toSet();
    final providerLang = ref.watch(translationReviewLanguageProvider);
    final activeUi = ref.read(uiMessageControllerProvider).activeLanguage;
    final active = providerLang != null && codes.contains(providerLang)
        ? providerLang
        : (codes.contains(activeUi)
              ? activeUi
              : (languages.isEmpty ? 'en' : languages.first.code));
    _lastKnownLang = active;
    final nativeName = languages
        .where((item) => item.code == active)
        .map((item) => item.nativeName)
        .firstWhere((name) => name.isNotEmpty, orElse: () => active);
    final direction = languages
        .where((item) => item.code == active)
        .map((item) => item.direction)
        .firstWhere((value) => value.isNotEmpty, orElse: () => 'LTR');

    final effectiveEntity = _entityType ?? _scope.entityType;
    final queue = ref.watch(
      translationReviewQueueProvider((
        lang: active,
        state: _stateFilter,
        entityType: effectiveEntity,
        page: _page,
      )),
    );
    final summaryAsync = ref.watch(
      translationReviewSummaryProvider((
        lang: active,
        entityType: effectiveEntity,
      )),
    );
    final summary = summaryAsync.asData?.value;
    final currentItems = queue.asData?.value ?? const <TranslationReviewItem>[];

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final isWideDesk = width >= 1200;

    // Header primary rules (Section 19): one filled primary per surface.
    final summaryTotal = summary?.total ?? 0;
    final targets = summary?.targets ?? 0;
    final missing = summary?.missing ?? 0;
    final pendingCount = summary?.countOf(TranslationReviewState.pending) ?? 0;
    final pendingNonSafety =
        pendingCount - (summary?.safetyCriticalPendingReview ?? 0);
    final showGenerate = summary != null && (missing > 0 || summaryTotal == 0);
    final generateLabel = missing > 0
        ? strings(
            PlatformAdminKeys.pageTranslationReviewGenerateCount,
            <String, Object?>{'count': missing},
          )
        : strings(
            _scope == ReviewScope.interfaceText
                ? PlatformAdminKeys.pageTranslationReviewGenerateUi
                : PlatformAdminKeys.pageTranslationReviewGenerate,
          );
    final showBulk = summary != null && pendingNonSafety > 0;
    final selectedCount = _selectedIds.length;

    Widget? floatingAction;
    if (!isDesktop) {
      if (selectedCount > 0) {
        floatingAction = PtFloatingAction(
          key: const Key('translation-review-approve-selected'),
          label: strings(
            PlatformAdminKeys.pageTranslationReviewApproveSelected,
            <String, Object?>{'count': selectedCount},
          ),
          icon: Icons.check_rounded,
          loading: _selectionBusy,
          onPressed: _selectionBusy
              ? null
              : () =>
                    _approveSelected(strings, active, nativeName, currentItems),
        );
      } else if (showGenerate) {
        floatingAction = PtFloatingAction(
          key: const Key('translation-review-generate'),
          label: generateLabel,
          icon: Icons.auto_awesome_rounded,
          loading: _generatingTranslations,
          onPressed: _generatingTranslations
              ? null
              : () => _generateTranslations(strings, active, nativeName),
        );
      }
    }

    final subtitle = summary == null
        ? nativeName
        : targets > 0
        ? strings(
            PlatformAdminKeys.translationReviewSubtitle,
            <String, Object?>{
              'language': _isolate(nativeName),
              'covered': summary.covered,
              'targets': targets,
              'missing': missing,
            },
          )
        : '$nativeName · '
              '${strings(PlatformAdminKeys.pageTranslationReviewSummaryPending)}: $pendingCount';

    final headerActions = <Widget>[];
    if (isDesktop) {
      if (showGenerate) {
        headerActions.add(
          PtButton(
            key: const Key('translation-review-generate'),
            label: generateLabel,
            icon: Icons.auto_awesome_rounded,
            variant: selectedCount > 0
                ? PtButtonVariant.ghost
                : PtButtonVariant.primary,
            busy: _generatingTranslations,
            onPressed: _generatingTranslations
                ? null
                : () => _generateTranslations(strings, active, nativeName),
          ),
        );
      }
      if (selectedCount > 0) {
        headerActions.add(
          PtButton(
            key: const Key('translation-review-approve-selected'),
            label: strings(
              PlatformAdminKeys.pageTranslationReviewApproveSelected,
              <String, Object?>{'count': selectedCount},
            ),
            icon: Icons.check_rounded,
            variant: PtButtonVariant.primary,
            busy: _selectionBusy,
            onPressed: _selectionBusy
                ? null
                : () => _approveSelected(
                    strings,
                    active,
                    nativeName,
                    currentItems,
                  ),
          ),
        );
      }
    } else {
      // Below 1024 the filled primary floats above the dock; the header only
      // carries secondary (ghost) actions.
      if (showGenerate && selectedCount > 0) {
        headerActions.add(
          PtButton(
            key: const Key('translation-review-generate'),
            label: generateLabel,
            icon: Icons.auto_awesome_rounded,
            variant: PtButtonVariant.ghost,
            busy: _generatingTranslations,
            onPressed: _generatingTranslations
                ? null
                : () => _generateTranslations(strings, active, nativeName),
          ),
        );
      }
    }
    if (showBulk) {
      final skipped = summary.safetyCriticalPendingReview;
      final bulkButton = PtButton(
        key: const Key('translation-review-bulk-approve'),
        label: strings(
          PlatformAdminKeys.translationReviewBulkApproveEligible,
          <String, Object?>{'count': pendingNonSafety},
        ),
        icon: Icons.done_all_rounded,
        variant: PtButtonVariant.ghost,
        busy: _bulkBusy,
        onPressed: _bulkBusy
            ? null
            : () => _bulkApprove(strings, active, nativeName, skipped: skipped),
      );
      headerActions.add(
        isDesktop && skipped > 0
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  bulkButton,
                  const SizedBox(height: 4),
                  Text(
                    strings(
                      PlatformAdminKeys.translationReviewBulkSkipped,
                      <String, Object?>{'skipped': skipped},
                    ),
                    style: context.ptType.meta,
                  ),
                ],
              )
            : bulkButton,
      );
    }

    final type = context.ptType;
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings(PlatformAdminKeys.translationReviewDeskTitle),
          style: type.page,
        ),
        const SizedBox(height: 4),
        PtLiveCounter(
          key: const Key('translation-review-coverage'),
          label: subtitle,
          value: '',
          child: Text(subtitle, style: type.meta),
        ),
      ],
    );

    final Widget header;
    if (isDesktop) {
      header = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: titleBlock),
          if (headerActions.isNotEmpty) ...[
            const SizedBox(width: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: headerActions,
            ),
          ],
        ],
      );
    } else {
      header = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleBlock,
          if (headerActions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: headerActions),
          ],
        ],
      );
    }

    final controls = _buildControls(
      context,
      strings: strings,
      languages: languages,
      activeLang: active,
      nativeName: nativeName,
      direction: direction,
      summary: summary,
      types: types,
    );

    // Jobs slot under the toolbar: the strip reserves its height only while
    // jobs are active, so the queue shifts exactly once when work starts
    // and once when the poll finishes it (scroll offset is preserved).
    final showJobsStrip = (summary?.jobs.active ?? 0) > 0;
    final failedCount = summary?.jobs.failed ?? 0;
    final jobsVisible = showJobsStrip || failedCount > 0;
    final jobsSlot = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showJobsStrip)
          _TranslationProgress(
            strings: strings,
            lang: active,
            entityType: effectiveEntity,
            languageName: nativeName,
          ),
        if (showJobsStrip && failedCount > 0) const SizedBox(height: 12),
        if (failedCount > 0)
          _FailedJobsNotice(
            strings: strings,
            lang: active,
            entityType: effectiveEntity,
            count: failedCount,
          ),
      ],
    );

    Widget queueBody(bool bounded) {
      return queue.when(
        loading: () => const _DeskSkeleton(),
        error: (error, _) => SingleChildScrollView(
          child: PtError(
            key: const Key('translation-review-queue-error'),
            message: strings(CommonKeys.stateError),
            retryLabel: strings(CommonKeys.buttonRetry),
            onRetry: () => ref.invalidate(translationReviewQueueProvider),
          ),
        ),
        data: (items) {
          final stateTotalForPage =
              summary?.countOf(_stateFilter) ?? items.length;
          if (items.isEmpty) {
            _schedulePageReconcile(stateTotalForPage);
            final notTranslatedYet =
                _stateFilter == TranslationReviewState.pending &&
                summaryTotal == 0 &&
                missing > 0;
            return _buildEmpty(
              context,
              strings,
              nativeName,
              notTranslatedYet: notTranslatedYet,
              missing: missing,
              isDesktop: isDesktop,
              onGenerate: () =>
                  _generateTranslations(strings, active, nativeName),
              onRetry: () => ref.invalidate(translationReviewQueueProvider),
            );
          }
          _scheduleItemReconcile(items);
          final index = items.indexWhere((item) => item.id == _selectedId);
          final activeIndex = index < 0 ? 0 : index;
          final item = items[activeIndex];
          final pageStart = _page * _kReviewPageSize + 1;
          final selectable = items
              .where(_isBulkSelectable)
              .toList(growable: false);
          final allSelected =
              selectable.isNotEmpty &&
              selectable.every((c) => _selectedIds.contains(c.id));
          final rail = _QueueSurface(
            strings: strings,
            types: types,
            items: items,
            selectedIndex: activeIndex,
            busyId: _busyId,
            selectedIds: _selectedIds,
            allSelected: allSelected,
            bounded: bounded,
            page: _page,
            total: stateTotalForPage,
            onToggle: _toggleSelect,
            onToggleSelectAll: () => _toggleSelectAll(items),
            onRowTap: (rowItem, rowIndex) =>
                _onRowTap(rowItem, items, rowIndex, strings, types),
            onPrevious: _page == 0 ? null : () => _selectPage(_page - 1),
            onNext: pageStart + items.length - 1 >= stateTotalForPage
                ? null
                : () => _selectPage(_page + 1),
          );
          if (!isWideDesk) return rail;
          final panel = _ReviewPanelSurface(
            strings: strings,
            types: types,
            item: item,
            position: activeIndex + 1,
            totalOnPage: items.length,
            busy: _busyId == item.id,
            onApprove: () async {
              await _approve(item, siblings: items, index: activeIndex);
            },
            onEdit: () async {
              await _edit(item, siblings: items, index: activeIndex);
            },
            onReject: () async {
              await _reject(item, siblings: items, index: activeIndex);
            },
          );
          final body = Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: width >= PtBreakpoints.wide ? 440 : 400,
                child: rail,
              ),
              const SizedBox(width: 16),
              Expanded(child: panel),
            ],
          );
          // A/R/E act on the focused string; J/K move through the page.
          // Plain letters only, gated to the wide desk where the panel is
          // visible; they never fight dialog text fields (own focus).
          final actionable = _isActionable(item);
          return CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.keyJ): () =>
                  _selectRow(items[(activeIndex + 1) % items.length].id),
              const SingleActivator(LogicalKeyboardKey.keyK): () => _selectRow(
                items[(activeIndex - 1 + items.length) % items.length].id,
              ),
              const SingleActivator(LogicalKeyboardKey.keyE): () =>
                  _edit(item, siblings: items, index: activeIndex),
              if (actionable) ...{
                const SingleActivator(LogicalKeyboardKey.keyA): () =>
                    _approve(item, siblings: items, index: activeIndex),
                const SingleActivator(LogicalKeyboardKey.keyR): () =>
                    _reject(item, siblings: items, index: activeIndex),
              },
            },
            child: Focus(autofocus: true, child: body),
          );
        },
      );
    }

    final tabBar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PtTabBar<ReviewScope>(
          values: ReviewScope.values,
          selected: _scope,
          labelOf: (scope) => strings(scope.labelKey),
          onChanged: _selectScope,
        ),
        if (width >= 700) ...[
          const SizedBox(height: 8),
          Text(
            strings(PlatformAdminKeys.pageTranslationReviewScopeHelp),
            style: type.meta,
          ),
        ],
      ],
    );

    final Widget layout;
    if (isDesktop) {
      layout = Padding(
        padding: context.ptGutterInsets.add(
          const EdgeInsets.only(top: 24, bottom: 24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 16),
            tabBar,
            const SizedBox(height: 16),
            controls,
            if (jobsVisible) ...[const SizedBox(height: 16), jobsSlot],
            const SizedBox(height: 16),
            Expanded(child: queueBody(true)),
          ],
        ),
      );
    } else {
      layout = SingleChildScrollView(
        padding: context.ptGutterInsets.add(
          const EdgeInsets.only(top: 24, bottom: 120),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 16),
            tabBar,
            const SizedBox(height: 16),
            controls,
            if (jobsVisible) ...[const SizedBox(height: 16), jobsSlot],
            const SizedBox(height: 16),
            queueBody(false),
          ],
        ),
      );
    }

    return PtShell(
      currentRoute: '/configuration/translations',
      floatingAction: floatingAction,
      child: layout,
    );
  }

  Widget _buildEmpty(
    BuildContext context,
    UiStrings strings,
    String nativeName, {
    required bool notTranslatedYet,
    required int missing,
    required bool isDesktop,
    required VoidCallback onGenerate,
    required VoidCallback onRetry,
  }) {
    final title = notTranslatedYet
        ? strings(
            PlatformAdminKeys.pageTranslationReviewEmptyNotTranslatedTitle,
          )
        : strings(
            PlatformAdminKeys.translationReviewEmptyForState,
            <String, Object?>{
              'state': _stateLabel(strings, _stateFilter),
              'language': _isolate(nativeName),
            },
          );
    final message = notTranslatedYet
        ? strings(
            PlatformAdminKeys.pageTranslationReviewEmptyNotTranslatedBody,
            <String, Object?>{
              'count': missing,
              'language': _isolate(nativeName),
            },
          )
        : strings(PlatformAdminKeys.pageTranslationReviewEmptyBody);
    return PtEmpty(
      key: const Key('translation-review-empty'),
      icon: Icons.translate_rounded,
      title: title,
      message: message,
      action: isDesktop
          ? PtButton(
              key: const Key('translation-review-empty-action'),
              label: notTranslatedYet
                  ? strings(
                      PlatformAdminKeys.pageTranslationReviewGenerateCount,
                      <String, Object?>{'count': missing},
                    )
                  : strings(CommonKeys.buttonRefresh),
              icon: notTranslatedYet
                  ? Icons.auto_awesome_rounded
                  : Icons.refresh_rounded,
              onPressed: notTranslatedYet ? onGenerate : onRetry,
            )
          : null,
    );
  }

  Widget _buildControls(
    BuildContext context, {
    required UiStrings strings,
    required List<PlatformLanguage> languages,
    required String activeLang,
    required String nativeName,
    required String direction,
    required TranslationReviewSummary? summary,
    required List<ReferenceRecord>? types,
  }) {
    final isRtlLang = direction.trim().toLowerCase() == 'rtl';
    final directionLabel = strings(
      isRtlLang
          ? PlatformAdminKeys.labelDirectionRtl
          : PlatformAdminKeys.labelDirectionLtr,
    );
    final languagePicker = _PickerTrigger(
      key: const Key('translation-review-language-select'),
      label: strings(PlatformAdminKeys.pageTranslationReviewLanguage),
      onTap: () async {
        final picked = await _showPickerSheet<String>(
          context: context,
          title: strings(PlatformAdminKeys.pageTranslationReviewLanguage),
          options: <({String value, String label, String? pillLabel})>[
            for (final lang in languages)
              (
                value: lang.code,
                label: lang.nativeName.isEmpty ? lang.code : lang.nativeName,
                pillLabel: strings(
                  lang.direction.trim().toLowerCase() == 'rtl'
                      ? PlatformAdminKeys.labelDirectionRtl
                      : PlatformAdminKeys.labelDirectionLtr,
                ),
              ),
          ],
          selected: activeLang,
        );
        if (picked != null && mounted) _selectLanguage(picked);
      },
      child: Row(
        children: [
          Flexible(child: Text(nativeName, style: context.ptType.body)),
          const SizedBox(width: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              activeLang,
              style: context.ptType.meta.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          PtPill(label: directionLabel, tone: PtTone.neutral, showDot: false),
        ],
      ),
    );

    Widget? entityPicker;
    if (_scope == ReviewScope.content) {
      final entityLabel = _entityType == null
          ? strings(PlatformAdminKeys.translationReviewEntityAll)
          : referenceCodeLabel(strings, types, _entityType!);
      entityPicker = _PickerTrigger(
        key: const Key('translation-review-entity-select'),
        label: strings(PlatformAdminKeys.pageTranslationReviewColumnEntity),
        onTap: () async {
          final picked = await _showPickerSheet<String?>(
            context: context,
            title: strings(PlatformAdminKeys.pageTranslationReviewColumnEntity),
            options: <({String? value, String label, String? pillLabel})>[
              (
                value: null,
                label: strings(PlatformAdminKeys.translationReviewEntityAll),
                pillLabel: null,
              ),
              for (final entity in _contentEntityTypes)
                (
                  value: entity,
                  label: referenceCodeLabel(strings, types, entity),
                  pillLabel: null,
                ),
            ],
            selected: _entityType,
          );
          if (picked != _entityType && mounted) _selectEntity(picked);
        },
        child: Text(entityLabel, style: context.ptType.body),
      );
    }

    final hasFilters =
        _stateFilter != TranslationReviewState.pending || _entityType != null;
    final stateChips = <Widget>[
      for (final state in TranslationReviewState.filters)
        _StateChip(
          key: Key('translation-review-filter-$state'),
          label:
              '${_stateLabel(strings, state)} · ${summary?.countOf(state) ?? 0}',
          selected: _stateFilter == state,
          onTap: () => _selectState(state),
        ),
    ];
    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...stateChips,
        if (hasFilters)
          PtButton(
            key: const Key('translation-review-clear-filters'),
            label: strings(PlatformAdminKeys.buttonClearFilters),
            variant: PtButtonVariant.ghost,
            onPressed: _clearFilters,
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        if (MediaQuery.sizeOf(context).width < 700) {
          // Phone: Language/Entity collapse into a Filters sheet; the
          // most-used state chips stay on the page in one scrolling row.
          final filterCount =
              (_entityType != null ? 1 : 0) +
              (_stateFilter != TranslationReviewState.pending ? 1 : 0);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Material(
                key: const Key('translation-review-filters-button'),
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(PtShape.pill),
                  onTap: () => _showFiltersSheet(
                    context,
                    strings: strings,
                    languages: languages,
                    activeLang: activeLang,
                    types: types,
                  ),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: PtPalette.card,
                      borderRadius: BorderRadius.circular(PtShape.pill),
                      border: Border.all(color: PtPalette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: PtPalette.ink,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          strings(PlatformAdminKeys.translationReviewFilters),
                          style: context.ptType.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (filterCount > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            constraints: const BoxConstraints(
                              minWidth: 22,
                              minHeight: 22,
                            ),
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: PtPalette.accent,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '$filterCount',
                              style: context.ptType.micro.copyWith(
                                color: PtPalette.onAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < stateChips.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        stateChips[i],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        }
        if (available >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 280, child: languagePicker),
              if (entityPicker != null) ...[
                const SizedBox(width: 12),
                SizedBox(width: 240, child: entityPicker),
              ],
              const SizedBox(width: 12),
              Expanded(child: chips),
            ],
          );
        }
        if (available >= 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: languagePicker),
                  if (entityPicker != null) ...[
                    const SizedBox(width: 12),
                    Expanded(child: entityPicker),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              chips,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            languagePicker,
            if (entityPicker != null) ...[
              const SizedBox(height: 12),
              entityPicker,
            ],
            const SizedBox(height: 12),
            chips,
          ],
        );
      },
    );
  }

  /// Phone-only staged filters: Language + Entity are edited locally in the
  /// sheet and only applied (URL + providers) when Apply is tapped.
  Future<void> _showFiltersSheet(
    BuildContext context, {
    required UiStrings strings,
    required List<PlatformLanguage> languages,
    required String activeLang,
    required List<ReferenceRecord>? types,
  }) async {
    final result = await showPtModal<({String lang, String? entity})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: _FiltersSheetContent(
            strings: strings,
            languages: languages,
            initialLang: activeLang,
            initialEntity: _entityType,
            showEntity: _scope == ReviewScope.content,
            types: types,
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result.lang != _lastKnownLang) _selectLanguage(result.lang);
    if (result.entity != _entityType) _selectEntity(result.entity);
  }
}

// ------------------------------------------------------------ filters sheet

class _FiltersSheetContent extends StatefulWidget {
  const _FiltersSheetContent({
    required this.strings,
    required this.languages,
    required this.initialLang,
    required this.initialEntity,
    required this.showEntity,
    required this.types,
  });

  final UiStrings strings;
  final List<PlatformLanguage> languages;
  final String initialLang;
  final String? initialEntity;
  final bool showEntity;
  final List<ReferenceRecord>? types;

  @override
  State<_FiltersSheetContent> createState() => _FiltersSheetContentState();
}

class _FiltersSheetContentState extends State<_FiltersSheetContent> {
  late String _pendingLang;
  String? _pendingEntity;

  @override
  void initState() {
    super.initState();
    _pendingLang = widget.initialLang;
    _pendingEntity = widget.initialEntity;
  }

  String get _defaultLang {
    for (final lang in widget.languages) {
      if (lang.isDefault) return lang.code;
    }
    return widget.languages.isEmpty
        ? _pendingLang
        : widget.languages.first.code;
  }

  String _nativeNameFor(String code) {
    for (final lang in widget.languages) {
      if (lang.code == code) {
        return lang.nativeName.isEmpty ? lang.code : lang.nativeName;
      }
    }
    return code;
  }

  String _directionFor(String code) {
    for (final lang in widget.languages) {
      if (lang.code == code) return lang.direction;
    }
    return 'LTR';
  }

  Future<void> _pickLanguage() async {
    final strings = widget.strings;
    final picked = await _showPickerSheet<String>(
      context: context,
      title: strings(PlatformAdminKeys.pageTranslationReviewLanguage),
      options: <({String value, String label, String? pillLabel})>[
        for (final lang in widget.languages)
          (
            value: lang.code,
            label: lang.nativeName.isEmpty ? lang.code : lang.nativeName,
            pillLabel: strings(
              lang.direction.trim().toLowerCase() == 'rtl'
                  ? PlatformAdminKeys.labelDirectionRtl
                  : PlatformAdminKeys.labelDirectionLtr,
            ),
          ),
      ],
      selected: _pendingLang,
    );
    if (picked != null && mounted) {
      setState(() => _pendingLang = picked);
    }
  }

  Future<void> _pickEntity() async {
    final strings = widget.strings;
    final picked = await _showPickerSheet<String?>(
      context: context,
      title: strings(PlatformAdminKeys.pageTranslationReviewColumnEntity),
      options: <({String? value, String label, String? pillLabel})>[
        (
          value: null,
          label: strings(PlatformAdminKeys.translationReviewEntityAll),
          pillLabel: null,
        ),
        for (final entity in _contentEntityTypes)
          (
            value: entity,
            label: referenceCodeLabel(strings, widget.types, entity),
            pillLabel: null,
          ),
      ],
      selected: _pendingEntity,
    );
    if (mounted) setState(() => _pendingEntity = picked);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final isRtl = _directionFor(_pendingLang).trim().toLowerCase() == 'rtl';
    final entityLabel = _pendingEntity == null
        ? strings(PlatformAdminKeys.translationReviewEntityAll)
        : referenceCodeLabel(strings, widget.types, _pendingEntity!);
    return PtSheet(
      title: strings(PlatformAdminKeys.translationReviewFilters),
      trailing: PtIconButton(
        icon: Icons.close_rounded,
        semanticLabel: strings(CommonKeys.buttonClose),
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PickerTrigger(
            key: const Key('translation-review-language-select'),
            label: strings(PlatformAdminKeys.pageTranslationReviewLanguage),
            onTap: _pickLanguage,
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    _nativeNameFor(_pendingLang),
                    style: context.ptType.body,
                  ),
                ),
                const SizedBox(width: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    _pendingLang,
                    style: context.ptType.meta.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PtPill(
                  label: strings(
                    isRtl
                        ? PlatformAdminKeys.labelDirectionRtl
                        : PlatformAdminKeys.labelDirectionLtr,
                  ),
                  tone: PtTone.neutral,
                  showDot: false,
                ),
              ],
            ),
          ),
          if (widget.showEntity) ...[
            const SizedBox(height: 12),
            _PickerTrigger(
              key: const Key('translation-review-entity-select'),
              label: strings(
                PlatformAdminKeys.pageTranslationReviewColumnEntity,
              ),
              onTap: _pickEntity,
              child: Text(entityLabel, style: context.ptType.body),
            ),
          ],
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              PtButton(
                key: const Key('translation-review-filters-reset'),
                label: strings(PlatformAdminKeys.translationReviewReset),
                variant: PtButtonVariant.ghost,
                onPressed: () => setState(() {
                  _pendingLang = _defaultLang;
                  _pendingEntity = null;
                }),
              ),
              PtButton(
                key: const Key('translation-review-filters-apply'),
                label: strings(PlatformAdminKeys.translationReviewApply),
                onPressed: () =>
                    Navigator.of(context)
                        .pop((lang: _pendingLang, entity: _pendingEntity)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ picker sheets

class _PickerTrigger extends StatelessWidget {
  const _PickerTrigger({
    required this.label,
    required this.child,
    required this.onTap,
    super.key,
  });

  final String label;
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: type.meta.copyWith(
            color: PtPalette.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: PtPalette.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PtShape.field),
            side: const BorderSide(color: PtPalette.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(PtShape.field),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Expanded(child: child),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.expand_more_rounded,
                    size: 20,
                    color: PtPalette.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<T?> _showPickerSheet<T>({
  required BuildContext context,
  required String title,
  required List<({T value, String label, String? pillLabel})> options,
  required T selected,
}) {
  return showPtModal<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: PtSheet(
          title: title,
          child: Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final option in options)
                    Material(
                      key: ValueKey('picker-option-${option.value}'),
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () =>
                            Navigator.of(sheetContext).pop(option.value),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 52),
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: option.value == selected
                                ? PtPalette.accentSoft
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              PtShape.control,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  option.label,
                                  style: sheetContext.ptType.body,
                                ),
                              ),
                              if (option.pillLabel != null) ...[
                                const SizedBox(width: 8),
                                PtPill(
                                  label: option.pillLabel!,
                                  tone: PtTone.neutral,
                                  showDot: false,
                                ),
                              ],
                              if (option.value == selected) ...[
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: PtPalette.accent,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------ confirm sheet

Future<bool> _showConfirmSheet(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  required Key confirmKey,
  required String cancelLabel,
  required String closeLabel,
  bool destructive = false,
}) async {
  final confirmed = await showPtModal<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: PtSheet(
          title: title,
          trailing: PtIconButton(
            icon: Icons.close_rounded,
            semanticLabel: closeLabel,
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(body, style: sheetContext.ptType.body),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  PtButton(
                    key: const Key('translation-review-confirm-cancel'),
                    label: cancelLabel,
                    variant: PtButtonVariant.ghost,
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                  ),
                  PtButton(
                    key: confirmKey,
                    label: confirmLabel,
                    variant: destructive
                        ? PtButtonVariant.danger
                        : PtButtonVariant.primary,
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return confirmed == true;
}

// ------------------------------------------------------------ text sheets

Future<String?> _showTextEntrySheet(
  BuildContext context, {
  required String title,
  required String label,
  required Key fieldKey,
  required String initialText,
  required String sourceText,
  required String saveLabel,
  required String cancelLabel,
  required String closeLabel,
  int maxLines = 4,
}) {
  return showPtModal<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: _TextEntrySheet(
          title: title,
          label: label,
          fieldKey: fieldKey,
          initialText: initialText,
          sourceText: sourceText,
          saveLabel: saveLabel,
          cancelLabel: cancelLabel,
          closeLabel: closeLabel,
          maxLines: maxLines,
        ),
      ),
    ),
  );
}

Future<String?> _showRejectNoteSheet(
  BuildContext context, {
  required String title,
  required String label,
  required String saveLabel,
  required String cancelLabel,
  required String closeLabel,
}) {
  return showPtModal<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: _TextEntrySheet(
          title: title,
          label: label,
          fieldKey: const Key('translation-review-reject-note'),
          initialText: '',
          sourceText: '',
          saveLabel: saveLabel,
          cancelLabel: cancelLabel,
          closeLabel: closeLabel,
          maxLines: 3,
        ),
      ),
    ),
  );
}

class _TextEntrySheet extends StatefulWidget {
  const _TextEntrySheet({
    required this.title,
    required this.label,
    required this.fieldKey,
    required this.initialText,
    required this.sourceText,
    required this.saveLabel,
    required this.cancelLabel,
    required this.closeLabel,
    required this.maxLines,
  });

  final String title;
  final String label;
  final Key fieldKey;
  final String initialText;
  final String sourceText;
  final String saveLabel;
  final String cancelLabel;
  final String closeLabel;
  final int maxLines;

  @override
  State<_TextEntrySheet> createState() => _TextEntrySheetState();
}

class _TextEntrySheetState extends State<_TextEntrySheet> {
  late final TextEditingController _controller;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    _hasText = widget.initialText.trim().isNotEmpty;
    _controller.addListener(_onChanged);
  }

  void _onChanged() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _hasText) setState(() => _hasText = hasText);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSheet(
      title: widget.title,
      trailing: PtIconButton(
        icon: Icons.close_rounded,
        semanticLabel: widget.closeLabel,
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.sourceText.isNotEmpty) ...[
            Text(widget.sourceText, style: type.meta),
            const SizedBox(height: 12),
          ],
          Text(
            widget.label,
            style: type.meta.copyWith(
              color: PtPalette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            key: widget.fieldKey,
            controller: _controller,
            autofocus: true,
            maxLines: widget.maxLines,
            style: type.body,
            decoration: InputDecoration(
              filled: true,
              fillColor: PtPalette.card,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PtShape.field),
                borderSide: const BorderSide(color: PtPalette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PtShape.field),
                borderSide: const BorderSide(color: PtPalette.focus, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              PtButton(
                key: const Key('translation-review-dialog-cancel'),
                label: widget.cancelLabel,
                variant: PtButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
              PtButton(
                key: const Key('translation-review-dialog-save'),
                label: widget.saveLabel,
                onPressed: _hasText
                    ? () => Navigator.of(context).pop(_controller.text)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ queue surface

class _StateChip extends StatelessWidget {
  const _StateChip({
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
    final type = context.ptType;
    return Material(
      color: selected ? PtPalette.accentSoft : PtPalette.card,
      borderRadius: BorderRadius.circular(PtShape.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PtShape.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PtShape.pill),
            border: Border.all(
              color: selected ? PtPalette.accent : PtPalette.border,
            ),
          ),
          child: Text(
            label,
            style: type.meta.copyWith(
              color: selected ? PtPalette.accent : PtPalette.ink,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _QueueSurface extends StatelessWidget {
  const _QueueSurface({
    required this.strings,
    required this.types,
    required this.items,
    required this.selectedIndex,
    required this.busyId,
    required this.selectedIds,
    required this.allSelected,
    required this.bounded,
    required this.page,
    required this.total,
    required this.onToggle,
    required this.onToggleSelectAll,
    required this.onRowTap,
    required this.onPrevious,
    required this.onNext,
  });

  final UiStrings strings;
  final List<ReferenceRecord>? types;
  final List<TranslationReviewItem> items;
  final int selectedIndex;
  final String? busyId;
  final Set<String> selectedIds;
  final bool allSelected;
  final bool bounded;
  final int page;
  final int total;
  final ValueChanged<TranslationReviewItem> onToggle;
  final VoidCallback onToggleSelectAll;
  final void Function(TranslationReviewItem item, int index) onRowTap;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  String _stateLabel(String state) => switch (state) {
    TranslationReviewState.reviewed => strings(
      PlatformAdminKeys.pageTranslationReviewFilterReviewed,
    ),
    TranslationReviewState.stale => strings(
      PlatformAdminKeys.pageTranslationReviewFilterStale,
    ),
    _ => strings(PlatformAdminKeys.pageTranslationReviewFilterPending),
  };

  PtTone _stateTone(String state) => switch (state) {
    TranslationReviewState.reviewed => PtTone.success,
    TranslationReviewState.stale => PtTone.danger,
    _ => PtTone.warning,
  };

  String _entityLabel(TranslationReviewItem item) {
    if (item.entityType == interfaceTextScopeType) {
      return strings(PlatformAdminKeys.pageTranslationReviewScopeInterfaceText);
    }
    return referenceCodeLabel(strings, types, item.entityType);
  }

  @override
  Widget build(BuildContext context) {
    final selectable = items.where(_isBulkSelectable).toList(growable: false);
    final pager = _QueuePager(
      strings: strings,
      page: page,
      total: total,
      onPrevious: onPrevious,
      onNext: onNext,
    );
    final selectAllRow = selectable.isEmpty
        ? null
        : Material(
            key: const Key('translation-review-select-all'),
            color: Colors.transparent,
            child: InkWell(
              onTap: onToggleSelectAll,
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 12, 4),
                child: Row(
                  children: [
                    IgnorePointer(
                      child: Checkbox(
                        value: allSelected,
                        onChanged: (_) {},
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        activeColor: PtPalette.accent,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        strings(
                          PlatformAdminKeys.translationReviewSelectAllPage,
                          <String, Object?>{'count': selectable.length},
                        ),
                        style: context.ptType.meta.copyWith(
                          color: PtPalette.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

    Widget rowAt(int i) => _RailRow(
      key: ValueKey('rail-row-${items[i].id}'),
      strings: strings,
      item: items[i],
      selected: i == selectedIndex,
      checked: selectedIds.contains(items[i].id),
      busy: busyId == items[i].id,
      statusLabel: _stateLabel(items[i].status),
      statusTone: _stateTone(items[i].status),
      entityLine:
          '${_entityLabel(items[i])} · '
          '${items[i].entityType == interfaceTextScopeType ? items[i].entityId : reviewFieldLabel(strings, items[i].field)}',
      onTap: () => onRowTap(items[i], i),
      onToggle: _isBulkSelectable(items[i]) ? () => onToggle(items[i]) : null,
    );

    final content = bounded
        ? Column(
            children: [
              if (selectAllRow != null) ...[
                selectAllRow,
                const Divider(height: 1, color: PtPalette.border),
              ],
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: items.length,
                  itemBuilder: (context, i) => rowAt(i),
                ),
              ),
              if (total > 0) ...[
                const Divider(height: 1, color: PtPalette.border),
                pager,
              ],
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (selectAllRow != null) ...[
                selectAllRow,
                const Divider(height: 1, color: PtPalette.border),
              ],
              for (var i = 0; i < items.length; i++) rowAt(i),
              if (total > 0) ...[
                const Divider(height: 1, color: PtPalette.border),
                pager,
              ],
            ],
          );

    // PtSurface sizes its child with unbounded height (min-size Column), so
    // a bounded rail must impose its height inside the surface.
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = bounded && constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : null;
        final clipped = ClipRRect(
          borderRadius: BorderRadius.circular(PtShape.card),
          child: content,
        );
        return PtSurface(
          key: const Key('translation-review-queue'),
          padding: EdgeInsets.zero,
          child: height == null
              ? clipped
              : SizedBox(height: height - 2, child: clipped),
        );
      },
    );
  }
}

class _RailRow extends StatelessWidget {
  const _RailRow({
    required this.strings,
    required this.item,
    required this.selected,
    required this.checked,
    required this.busy,
    required this.statusLabel,
    required this.statusTone,
    required this.entityLine,
    required this.onTap,
    this.onToggle,
    super.key,
  });

  final UiStrings strings;
  final TranslationReviewItem item;
  final bool selected;
  final bool checked;
  final bool busy;
  final String statusLabel;
  final PtTone statusTone;
  final String entityLine;
  final VoidCallback onTap;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final title = item.sourceText.isEmpty ? item.field : item.sourceText;
    return Semantics(
      button: true,
      selected: selected,
      checked: checked,
      label: title,
      child: Material(
        key: Key('translation-review-row-${item.id}'),
        color: selected ? PtPalette.accentSoft : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 10, 12, 10),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PtPalette.border)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: onToggle != null
                        ? Checkbox(
                            value: checked,
                            onChanged: (_) => onToggle!(),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            activeColor: PtPalette.accent,
                          )
                        : null,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          PtPill(label: statusLabel, tone: statusTone),
                          if (item.safetyCritical)
                            PtPill(
                              label: strings(
                                PlatformAdminKeys
                                    .pageTranslationReviewSafetyBadge,
                              ),
                              tone: PtTone.danger,
                            ),
                          if (busy)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: type.body.copyWith(
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: selected ? PtPalette.accent : PtPalette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(entityLine, style: type.meta),
                    ],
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

class _QueuePager extends StatelessWidget {
  const _QueuePager({
    required this.strings,
    required this.page,
    required this.total,
    required this.onPrevious,
    required this.onNext,
  });

  final UiStrings strings;
  final int page;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final totalPages = total <= 0 ? 1 : ((total - 1) ~/ _kReviewPageSize) + 1;
    final rowsLabel = strings(
      total == 1
          ? PlatformAdminKeys.translationReviewRowsOne
          : PlatformAdminKeys.translationReviewRowsMany,
      <String, Object?>{'count': total},
    );
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsetsDirectional.all(8),
      child: Row(
        children: [
          PtIconButton(
            key: const Key('translation-review-page-prev'),
            icon: isRtl
                ? Icons.chevron_right_rounded
                : Icons.chevron_left_rounded,
            semanticLabel: strings(CommonKeys.buttonPrevious),
            onPressed: onPrevious,
          ),
          Expanded(
            child: Text(
              '${strings(PlatformAdminKeys.translationReviewPageLabel, <String, Object?>{'page': page + 1, 'pages': totalPages})} · $rowsLabel',
              textAlign: TextAlign.center,
              style: context.ptType.meta.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          PtIconButton(
            key: const Key('translation-review-page-next'),
            icon: isRtl
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            semanticLabel: strings(CommonKeys.buttonNext),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ review panel

class _ReviewPanelSurface extends StatelessWidget {
  const _ReviewPanelSurface({
    required this.strings,
    required this.types,
    required this.item,
    required this.position,
    required this.totalOnPage,
    required this.busy,
    required this.onApprove,
    required this.onEdit,
    required this.onReject,
  });

  final UiStrings strings;
  final List<ReferenceRecord>? types;
  final TranslationReviewItem item;
  final int position;
  final int totalOnPage;
  final bool busy;
  final Future<void> Function() onApprove;
  final Future<void> Function() onEdit;
  final Future<void> Function() onReject;

  @override
  Widget build(BuildContext context) {
    // See _QueueSurface: impose the bounded height inside PtSurface so the
    // panel body's Expanded scroll area gets a finite height.
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : null;
        final clipped = ClipRRect(
          borderRadius: BorderRadius.circular(PtShape.card),
          child: _ReviewPanelBody(
            strings: strings,
            types: types,
            item: item,
            position: position,
            totalOnPage: totalOnPage,
            busy: busy,
            onApprove: busy ? null : () => onApprove(),
            onEdit: busy ? null : () => onEdit(),
            onReject: busy ? null : () => onReject(),
          ),
        );
        return PtSurface(
          key: const Key('translation-review-panel'),
          padding: EdgeInsets.zero,
          child: height == null
              ? clipped
              : SizedBox(height: height - 2, child: clipped),
        );
      },
    );
  }
}

class _ReviewPanelBody extends StatelessWidget {
  const _ReviewPanelBody({
    required this.strings,
    required this.types,
    required this.item,
    required this.position,
    required this.totalOnPage,
    required this.busy,
    required this.onApprove,
    required this.onEdit,
    required this.onReject,
    this.showIdentityHeader = true,
    this.expandTarget = true,
  });

  final UiStrings strings;
  final List<ReferenceRecord>? types;
  final TranslationReviewItem item;
  final int position;
  final int totalOnPage;
  final bool busy;

  /// False in the panel sheet, whose title already carries the identity line.
  final bool showIdentityHeader;

  /// True for the inline desk panel (target fills the remaining height);
  /// false in the sheet (target sizes to its content up to the sheet max).
  final bool expandTarget;

  final VoidCallback? onApprove;
  final VoidCallback? onEdit;
  final VoidCallback? onReject;

  String _stateLabel(String state) => switch (state) {
    TranslationReviewState.reviewed => strings(
      PlatformAdminKeys.pageTranslationReviewFilterReviewed,
    ),
    TranslationReviewState.stale => strings(
      PlatformAdminKeys.pageTranslationReviewFilterStale,
    ),
    _ => strings(PlatformAdminKeys.pageTranslationReviewFilterPending),
  };

  PtTone _stateTone(String state) => switch (state) {
    TranslationReviewState.reviewed => PtTone.success,
    TranslationReviewState.stale => PtTone.danger,
    _ => PtTone.warning,
  };

  String _originLabel(String origin) {
    switch (origin.trim().toUpperCase()) {
      case 'MACHINE':
        return strings(PlatformAdminKeys.translationReviewOriginMachine);
      case 'MANUAL':
        return strings(PlatformAdminKeys.translationReviewOriginManual);
      default:
        return humanizeStatusCode(origin);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final approved = item.status == TranslationReviewState.reviewed;
    final source = item.sourceText.isEmpty ? item.field : item.sourceText;
    // Keyboard shortcuts are desktop-only help; below 1024 they overlap.
    final showShortcuts = MediaQuery.sizeOf(context).width >= 1024;

    final headerBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showIdentityHeader) ...[
          Text(
            _panelIdentityLine(strings, types, item, position, totalOnPage),
            style: type.cardTitle,
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PtPill(
              label: _stateLabel(item.status),
              tone: _stateTone(item.status),
            ),
            if (item.safetyCritical)
              PtPill(
                label: strings(
                  PlatformAdminKeys.pageTranslationReviewSafetyBadge,
                ),
                tone: PtTone.danger,
              ),
            if (item.origin.trim().isNotEmpty)
              PtPill(
                label: _originLabel(item.origin),
                tone: PtTone.neutral,
                showDot: false,
              ),
            if (item.provider.isNotEmpty)
              PtPill(
                label:
                    '${strings(PlatformAdminKeys.pageTranslationReviewColumnProvider)} · ${item.provider}',
                tone: PtTone.neutral,
                showDot: false,
              ),
          ],
        ),
        if (item.safetyCritical) ...[
          const SizedBox(height: 8),
          Text(
            strings(PlatformAdminKeys.translationReviewSafetyIndividualReview),
            style: type.meta.copyWith(
              color: PtPalette.danger,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          strings(PlatformAdminKeys.pageTranslationReviewColumnSource),
          style: type.eyebrow,
        ),
        const SizedBox(height: 4),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            source,
            style: type.body.copyWith(
              fontSize: 19,
              height: 28 / 19,
              fontWeight: FontWeight.w700,
              color: PtPalette.ink,
            ),
          ),
        ),
      ],
    );

    final provenance = Text(
      strings(
        approved
            ? PlatformAdminKeys.pageTranslationReviewColumnApproved
            : PlatformAdminKeys.pageTranslationReviewColumnMachine,
      ),
      style: type.eyebrow.copyWith(
        color: approved ? PtPalette.success : PtPalette.warning,
      ),
    );
    final targetText = Text(
      item.body.isEmpty ? _emptyBodyMark : item.body,
      textDirection: reviewDirection(item.lang),
      textAlign: TextAlign.start,
      style: type.body.copyWith(fontSize: 15, height: 22 / 15),
    );

    Widget targetContainer(bool innerScroll) => Container(
      margin: EdgeInsetsDirectional.fromSTEB(20, 0, 20, innerScroll ? 12 : 0),
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: approved ? PtPalette.successSoft : PtPalette.warningSoft,
        borderRadius: BorderRadius.circular(PtShape.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: innerScroll ? MainAxisSize.max : MainAxisSize.min,
        children: [
          provenance,
          const SizedBox(height: 4),
          if (innerScroll)
            Expanded(child: SingleChildScrollView(child: targetText))
          else
            targetText,
        ],
      ),
    );

    final noteText = item.reviewNote.isEmpty
        ? null
        : Text(
            item.reviewNote,
            style: type.body.copyWith(color: PtPalette.muted),
          );

    final footer = Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: PtPalette.card,
        border: Border(top: BorderSide(color: PtPalette.border)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (showShortcuts)
            Text(
              [
                strings(PlatformAdminKeys.shortcutApprove),
                strings(PlatformAdminKeys.shortcutReject),
                strings(PlatformAdminKeys.shortcutEdit),
                strings(PlatformAdminKeys.shortcutMove),
              ].join(' · '),
              style: type.micro,
            ),
          // Per-state rules kept exactly from the legacy desk:
          // REVIEWED rows hide Approve/Reject (read-only for decisions)
          // but keep Edit; every other state shows all three.
          if (!approved)
            PtButton(
              key: const Key('translation-review-reject'),
              label: strings(
                PlatformAdminKeys.pageTranslationReviewActionReject,
              ),
              variant: PtButtonVariant.danger,
              onPressed: onReject,
            ),
          PtButton(
            key: const Key('translation-review-edit'),
            label: strings(PlatformAdminKeys.pageTranslationReviewActionEdit),
            variant: PtButtonVariant.tonal,
            onPressed: onEdit,
          ),
          if (!approved)
            PtButton(
              key: const Key('translation-review-approve'),
              label: strings(
                PlatformAdminKeys.pageTranslationReviewActionApprove,
              ),
              icon: Icons.check_rounded,
              variant: PtButtonVariant.primary,
              busy: busy,
              onPressed: onApprove,
            ),
        ],
      ),
    );

    if (expandTarget) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 12),
              child: headerBlock,
            ),
          ),
          Expanded(child: targetContainer(true)),
          if (noteText != null)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 12),
              child: noteText,
            ),
          footer,
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 12),
            children: [
              headerBlock,
              const SizedBox(height: 16),
              targetContainer(false),
              if (noteText != null) ...[const SizedBox(height: 12), noteText],
            ],
          ),
        ),
        footer,
      ],
    );
  }
}

class _PanelSheetContent extends StatefulWidget {
  const _PanelSheetContent({
    required this.strings,
    required this.item,
    required this.siblings,
    required this.index,
    required this.types,
    required this.title,
    required this.closeLabel,
    required this.onApprove,
    required this.onEdit,
    required this.onReject,
  });

  final UiStrings strings;
  final TranslationReviewItem item;
  final List<TranslationReviewItem> siblings;
  final int index;
  final List<ReferenceRecord>? types;
  final String title;
  final String closeLabel;
  final Future<bool> Function() onApprove;
  final Future<bool> Function() onEdit;
  final Future<bool> Function() onReject;

  @override
  State<_PanelSheetContent> createState() => _PanelSheetContentState();
}

class _PanelSheetContentState extends State<_PanelSheetContent> {
  bool _busy = false;

  Future<void> _run(Future<bool> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await action();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return PtSheet(
      title: widget.title,
      trailing: PtIconButton(
        key: const Key('translation-review-panel-close'),
        icon: Icons.close_rounded,
        semanticLabel: widget.closeLabel,
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: Flexible(
        child: _ReviewPanelBody(
          strings: widget.strings,
          types: widget.types,
          item: item,
          position: widget.index + 1,
          totalOnPage: widget.siblings.length,
          showIdentityHeader: false,
          expandTarget: false,
          busy: _busy,
          onApprove: _busy ? null : () => _run(widget.onApprove),
          onEdit: _busy ? null : () => _run(widget.onEdit),
          onReject: _busy ? null : () => _run(widget.onReject),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ progress/failed

/// Machine-translation progress for the selected language + scope.
///
/// Renders nothing when no job is queued or running. While work is in flight
/// it refreshes the summary and the queue every few seconds, so "Pending: 0"
/// is never mistaken for "nothing is happening".
class _TranslationProgress extends ConsumerStatefulWidget {
  const _TranslationProgress({
    required this.strings,
    required this.lang,
    required this.entityType,
    required this.languageName,
  });

  final UiStrings strings;
  final String lang;
  final String entityType;
  final String languageName;

  @override
  ConsumerState<_TranslationProgress> createState() =>
      _TranslationProgressState();
}

class _TranslationProgressState extends ConsumerState<_TranslationProgress> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      ref.invalidate(translationReviewSummaryProvider);
      ref.invalidate(translationReviewQueueProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref
        .watch(
          translationReviewSummaryProvider((
            lang: widget.lang,
            entityType: widget.entityType,
          )),
        )
        .asData
        ?.value;
    final jobs = summary?.jobs ?? const TranslationJobProgress.empty();
    if (jobs.active == 0) return const SizedBox.shrink();

    final strings = widget.strings;
    final type = context.ptType;

    Widget stat(UiMessageKey labelKey, int count, {bool danger = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(strings(labelKey), style: type.meta),
        const SizedBox(width: 6),
        Text(
          '$count',
          style: type.number.copyWith(
            fontWeight: FontWeight.w700,
            color: danger ? PtPalette.danger : PtPalette.ink,
          ),
        ),
      ],
    );

    return PtSurface(
      key: const Key('translation-review-progress'),
      padding: const EdgeInsetsDirectional.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.autorenew_rounded,
                size: 16,
                color: PtPalette.accent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings(
                    PlatformAdminKeys.translationReviewProgressStripTitle,
                    <String, Object?>{
                      'language': _isolate(widget.languageName),
                    },
                  ),
                  style: type.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(PtShape.pill),
            child: LinearProgressIndicator(
              value: jobs.fraction,
              minHeight: 6,
              backgroundColor: PtPalette.track,
              color: PtPalette.accent,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              stat(PlatformAdminKeys.translationReviewJobsQueued, jobs.pending),
              stat(
                PlatformAdminKeys.translationReviewJobsRunning,
                jobs.running,
              ),
              stat(PlatformAdminKeys.translationReviewJobsDone, jobs.done),
              stat(
                PlatformAdminKeys.translationReviewJobsFailed,
                jobs.failed,
                danger: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The strings the provider could not translate, with a retry that requeues
/// them without spending another attempt.
class _FailedJobsNotice extends ConsumerWidget {
  const _FailedJobsNotice({
    required this.strings,
    required this.lang,
    required this.entityType,
    required this.count,
  });

  final UiStrings strings;
  final String lang;
  final String entityType;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PtBanner(
      key: const Key('translation-review-failed-banner'),
      tone: PtTone.warning,
      message: strings(
        PlatformAdminKeys.translationReviewFailedBanner,
        <String, Object?>{'count': count},
      ),
      action: PtButton(
        key: const Key('translation-review-failed'),
        label: strings(PlatformAdminKeys.translationReviewFailedReview),
        variant: PtButtonVariant.tonal,
        onPressed: () => _open(context, ref),
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final retried = await showPtModal<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
          ),
          child: _FailedJobsSheetContent(
            strings: strings,
            lang: lang,
            entityType: entityType,
          ),
        ),
      ),
    );
    if (retried == null || !context.mounted) return;
    ref.invalidate(translationReviewSummaryProvider);
    ref.invalidate(translationReviewQueueProvider);
    ref.invalidate(failedTranslationJobsProvider);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: PtPalette.accent,
        content: Text(
          strings(
            PlatformAdminKeys.pageTranslationReviewFailedRetried,
            <String, Object?>{'count': retried},
          ),
          style: const TextStyle(color: PtPalette.onAccent),
        ),
      ),
    );
  }
}

class _FailedJobsSheetContent extends ConsumerStatefulWidget {
  const _FailedJobsSheetContent({
    required this.strings,
    required this.lang,
    required this.entityType,
  });

  final UiStrings strings;
  final String lang;
  final String entityType;

  @override
  ConsumerState<_FailedJobsSheetContent> createState() =>
      _FailedJobsSheetContentState();
}

class _FailedJobsSheetContentState
    extends ConsumerState<_FailedJobsSheetContent> {
  bool _busy = false;
  String? _error;

  Future<void> _confirmRetry(int count) async {
    if (_busy) return;
    final strings = widget.strings;
    final confirmed = await _showConfirmSheet(
      context,
      title: strings(PlatformAdminKeys.translationReviewFailedRetryAll),
      body: strings(
        PlatformAdminKeys.translationReviewFailedRetryConfirmBody,
        <String, Object?>{'count': count},
      ),
      confirmLabel: strings(PlatformAdminKeys.translationReviewFailedRetryAll),
      confirmKey: const Key('failed-jobs-retry-confirm'),
      cancelLabel: strings(CommonKeys.buttonCancel),
      closeLabel: strings(CommonKeys.buttonClose),
    );
    if (confirmed != true || !mounted) return;
    await _retry();
  }

  Future<void> _retry() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final retried = await ref
          .read(platformConfigApiProvider)
          .retryFailedJobs(
            lang: widget.lang,
            entityType: widget.entityType.isEmpty ? null : widget.entityType,
          );
      if (!mounted) return;
      Navigator.of(context).pop(retried);
    } on Object catch (error) {
      // Keep the sheet (and its list) open with the mapped error so the
      // reviewer can read it and retry again.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _failureCopyText(widget.strings, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final jobs = ref.watch(
      failedTranslationJobsProvider((
        lang: widget.lang,
        entityType: widget.entityType,
      )),
    );
    final failedCount = jobs.asData?.value.length ?? 0;
    return PtSheet(
      title: strings(
        PlatformAdminKeys.pageTranslationReviewFailedTitleCount,
        <String, Object?>{'count': failedCount},
      ),
      trailing: PtIconButton(
        icon: Icons.close_rounded,
        semanticLabel: strings(CommonKeys.buttonClose),
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
      ),
      child: Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: jobs.when(
                loading: () => const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                error: (_, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: PtError(
                    key: const Key('translation-review-failed-jobs-error'),
                    message: strings(CommonKeys.stateError),
                    retryLabel: strings(CommonKeys.buttonRetry),
                    onRetry: () => ref.invalidate(
                      failedTranslationJobsProvider((
                        lang: widget.lang,
                        entityType: widget.entityType,
                      )),
                    ),
                  ),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return Center(
                      child: Text(
                        strings(
                          PlatformAdminKeys.pageTranslationReviewFailedEmpty,
                        ),
                        style: context.ptType.body,
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: PtPalette.border),
                    itemBuilder: (context, index) {
                      final job = items[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              job.source.isEmpty ? job.entityId : job.source,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.ptType.body.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${job.entityId} · ${_errorLabel(strings, job.error)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.ptType.meta,
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              PtBanner(
                key: const Key('failed-jobs-error'),
                tone: PtTone.danger,
                message: _error!,
              ),
              const SizedBox(height: 12),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                PtButton(
                  key: const Key('failed-jobs-close'),
                  label: strings(CommonKeys.buttonClose),
                  variant: PtButtonVariant.ghost,
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                ),
                PtButton(
                  key: const Key('failed-jobs-retry'),
                  label: strings(
                    PlatformAdminKeys.translationReviewFailedRetryAll,
                  ),
                  icon: Icons.refresh_rounded,
                  busy: _busy,
                  onPressed: _busy || failedCount == 0
                      ? null
                      : () => _confirmRetry(failedCount),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The job error is a machine code with internal token names; the admin gets a
/// plain reason instead.
String _errorLabel(UiStrings strings, String error) {
  if (error.startsWith('PLACEHOLDER_LOST')) {
    return strings(
      PlatformAdminKeys.pageTranslationReviewFailedErrorPlaceholder,
    );
  }
  return switch (error) {
    // Provider failure codes map to plain copy; they are not lifecycle states.
    // gate-allow: behaviour
    'TRUNCATED' => strings(
      PlatformAdminKeys.pageTranslationReviewFailedErrorTruncated,
    ),
    // gate-allow: behaviour
    'NO_CHANGE' => strings(
      PlatformAdminKeys.pageTranslationReviewFailedErrorNoChange,
    ),
    // gate-allow: behaviour
    'RATE_LIMITED' => strings(
      PlatformAdminKeys.pageTranslationReviewFailedErrorRateLimited,
    ),
    _ => strings(PlatformAdminKeys.pageTranslationReviewFailedErrorOther),
  };
}

// ------------------------------------------------------------ skeleton

class _DeskSkeleton extends StatelessWidget {
  const _DeskSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1200;
        final rail = PtSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) const SizedBox(height: 16),
                const PtSkeleton(height: 14, width: 180),
                const SizedBox(height: 6),
                const PtSkeleton(height: 12, width: 90),
              ],
            ],
          ),
        );
        const panel = PtSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              PtSkeleton(height: 26, width: 140),
              SizedBox(height: 18),
              PtSkeleton(height: 22, width: 300),
              SizedBox(height: 10),
              PtSkeleton(height: 22, width: 240),
              SizedBox(height: 18),
              PtSkeleton(height: 76),
            ],
          ),
        );
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const PtSkeleton(height: 34, width: 260),
              const SizedBox(height: 10),
              const PtSkeleton(height: 16, width: 340),
              const SizedBox(height: 20),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 420, child: rail),
                    const SizedBox(width: 16),
                    const Expanded(child: panel),
                  ],
                )
              else ...[
                rail,
                const SizedBox(height: 16),
                panel,
              ],
            ],
          ),
        );
      },
    );
  }
}
