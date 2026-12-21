part of 'item_sheet_form.dart';

/// Save, skip and exit flows of the item sheet, split out of
/// `item_sheet_form.dart` to respect the 400-line cap. The extension shares
/// the state's private members because it lives in the same library.
extension _ItemSheetSaveFlows on _ItemSheetFormState {
  Future<void> _runSave({required bool advance}) async {
    final outcome = await _controller.save();
    if (!mounted) return;
    switch (outcome) {
      case ItemSaveSuccess(offline: final offline):
        if (!offline) invalidateAfterAssessmentSave(ref, jobId);
        _setErrorText(null);
        if (offline && advance) {
          showAppSnackBar(
            context,
            message: UiStrings.of(context)(
              TechnicianKeys.technicianItemOfflineSaved,
            ),
          );
        }
        if (advance) _advanceToNext();
      case ItemSaveValidationFailed():
        _revealValidation();
        focusFirstInvalidItemField(
          _controller,
          measurementFocuses: _measurementFocuses,
          scoreFocus: _scoreFocus,
          scoreReasonFocus: _scoreReasonFocus,
          notesFocus: _notesFocus,
          fieldFocusFor: _focusNodeFor,
        );
      case ItemSaveFailure(alreadyBusy: true):
        break;
      case ItemSaveFailure():
        _setErrorText(
          assessmentFailureMessage(
            UiStrings.of(context),
            Localizations.localeOf(context).languageCode,
            _controller,
          ),
        );
    }
  }

  void _saveManual() {
    _revealValidation();
    _runSave(advance: true);
  }

  void _advanceToNext() {
    if (!mounted) return;
    final next = widget.nextItemCode;
    if (next == null) {
      widget.onClose();
      return;
    }
    context.pushReplacement(
      '/jobs/${Uri.encodeComponent(widget.jobId)}/items/${Uri.encodeComponent(next)}',
    );
  }

  void _skip() {
    if (_controller.skip()) _runSave(advance: true);
  }

  Future<void> _requestExit() => handleItemSheetExit(
    context: context,
    isDirty: () => _controller.hasUnsavedChanges,
    canSave: () => _controller.canSave,
    save: () => _runSave(advance: false),
    close: widget.onClose,
  );
}
