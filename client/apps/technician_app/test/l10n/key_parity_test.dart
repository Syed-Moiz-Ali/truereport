import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Technician bundle parity guard (T0).
///
/// Every `TechnicianKeys`/`CommonKeys` constant referenced from `lib/` must
/// resolve in the EN bundles and in AR/ES/FR, modulo the frozen debt sets
/// below (the server bundles are no-touch in T0; later translation waves
/// shrink them — equality assertions force that). No bundle value may be
/// empty, no non-EN bundle may carry orphan keys, and no referenced prose
/// key may read byte-identical to English in AR/ES/FR outside the
/// by-design allowlist. Test message maps, if any appear, must match EN
/// exactly (the platform-admin W8a.5 lesson: hand-written maps hid 44
/// blank strings).

/// Reference-key debt frozen at T0 (server bundles are no-touch in T0;
/// these sets must only shrink as later waves translate).
const Map<String, Set<String>> _knownMissingByLang = <String, Set<String>>{
  'ar': <String>{
    'maxTyreAge',
    'queueCurrentSynced',
    'seedSuccess',
    'signInExampleStarted',
    'stepBasicsHelp',
    'technicianAllCaughtUp',
    'technicianOfTotal',
    'technicianQueueNothingScheduled',
    'technicianRampNothingTodayBody',
    'technicianRampOverdue',
    'technicianScoreHint',
    'technicianSummaryReadyBody',
    'technicianTapToRotate',
    'technicianWelcomeBack',
  },
  'es': <String>{
    'addVideo',
    'assignmentAccept',
    'assignmentDecline',
    'assignmentDeclineReason',
    'assignmentInvitation',
    'jobsAcknowledge',
    'jobsClose',
    'jobsHistory',
    'jobsReceiptReason',
    'jobsStatusClosed',
    'notification.JOB_ASSIGNED',
    'notification.JOB_CANCELLED',
    'notification.JOB_CLOSED',
    'notification.JOB_PUBLISHED',
    'notification.JOB_REASSIGNED',
    'notification.JOB_REJECTED',
    'notification.JOB_REOPENED',
    'notification.JOB_UNASSIGNED',
    'notification.assignment',
    'notification.reminder',
    'notification.review',
    'notification.system',
    'technicianAttachedDocument',
    'technicianBackToSummary',
    'technicianBayAllCaughtUp',
    'technicianBayApply',
    'technicianBayClear',
    'technicianBayDone',
    'technicianBayDoneLabel',
    'technicianBayDoneRow',
    'technicianBayDoneToday',
    'technicianBayEmptyBody',
    'technicianBayFilterDay',
    'technicianBayFilterStatus',
    'technicianBayFilterTitle',
    'technicianBayInProgress',
    'technicianBayInProgressLabel',
    'technicianBayItemsOf',
    'technicianBayJobsCount',
    'technicianBayLaterToday',
    'technicianBayLive',
    'technicianBayNext',
    'technicianBayNoCar',
    'technicianBayNoResults',
    'technicianBayScheduledCount',
    'technicianBaySearchHint',
    'technicianBaySearchLoaded',
    'technicianBayTitle',
    'technicianBayToStart',
    'technicianBayToStartLabel',
    'technicianChangesRequested',
    'technicianCompletedBody',
    'technicianCompletedErrorBody',
    'technicianCompletedTitle',
    'technicianConflictAlreadyResolved',
    'technicianConflictCannotReapply',
    'technicianConflictChanged',
    'technicianConflictChangedAgain',
    'technicianConflictCounter',
    'technicianConflictKeepMine',
    'technicianConflictKeepMineNote',
    'technicianConflictKept',
    'technicianConflictLater',
    'technicianConflictNext',
    'technicianConflictSingle',
    'technicianConflictTitle',
    'technicianConflictUseWorkshop',
    'technicianConflictWorkshop',
    'technicianConflictWorkshopNote',
    'technicianConflictYours',
    'technicianDeckCheckAction',
    'technicianDeckCheckItem',
    'technicianDeckContinueAction',
    'technicianDeckContinueItem',
    'technicianDeckEyebrow',
    'technicianDeckFinishJob',
    'technicianDeckNext',
    'technicianDeckOfflinePending',
    'technicianDeckSections',
    'technicianDeckSeeAll',
    'technicianDeckStatusLine',
    'technicianDeckSummaryAction',
    'technicianDeckThen',
    'technicianDeckTitle',
    'technicianDeleteEvidenceBody',
    'technicianEvidenceCaptionOptional',
    'technicianEvidenceChooseFile',
    'technicianEvidenceChooseGallery',
    'technicianEvidenceDeleted',
    'technicianEvidenceRecordVideo',
    'technicianEvidenceTakePhoto',
    'technicianInboxEmpty',
    'technicianInboxFallbackTitle',
    'technicianInboxHoursAgo',
    'technicianInboxJustNow',
    'technicianInboxLoadMore',
    'technicianInboxMarkRead',
    'technicianInboxMinutesAgo',
    'technicianInboxOffline',
    'technicianInboxTitle',
    'technicianInboxTodayAt',
    'technicianInboxUnread',
    'technicianItemAddDocument',
    'technicianItemAddPhoto',
    'technicianItemAddVideo',
    'technicianItemClose',
    'technicianItemEvidenceCount',
    'technicianItemEvidenceTitle',
    'technicianItemMoreDocsRequired',
    'technicianItemMoreOptions',
    'technicianItemMorePhotosRequired',
    'technicianItemMoreVideosRequired',
    'technicianItemOfflineSaved',
    'technicianItemRequiredCount',
    'technicianItemSaveNext',
    'technicianItemSavedInline',
    'technicianItemScore',
    'technicianItemSkip',
    'technicianItemUseSuggestion',
    'technicianJobAccept',
    'technicianJobAddPhoto',
    'technicianJobAllAnswered',
    'technicianJobChangesRequested',
    'technicianJobContinueWithoutPhoto',
    'technicianJobDecline',
    'technicianJobDeclineConfirm',
    'technicianJobDeclineJob',
    'technicianJobDeclineReasonRequired',
    'technicianJobEmptySection',
    'technicianJobInvitationTitle',
    'technicianJobJumpNext',
    'technicianJobLoading',
    'technicianJobOpenNext',
    'technicianJobOpenNextItem',
    'technicianJobPendingSync',
    'technicianJobPhotoMissing',
    'technicianJobReadOnly',
    'technicianJobReviewSignOff',
    'technicianJobSections',
    'technicianJobSummary',
    'technicianJobView',
    'technicianJobViewSummary',
    'technicianMarkPhotoAction',
    'technicianMarkPhotoDone',
    'technicianMarkPhotoHint',
    'technicianMarkPhotoRedo',
    'technicianMarkPhotoTitle',
    'technicianMarkupColorAmber',
    'technicianMarkupColorRed',
    'technicianMarkupColorWhite',
    'technicianMarkupLoading',
    'technicianQueueActionContinue',
    'technicianQueueActionFinish',
    'technicianQueueActionView',
    'technicianQueueCancelled',
    'technicianQueueClearFilters',
    'technicianQueueFilterAllDates',
    'technicianQueueFilterDates',
    'technicianQueueFilterPickDate',
    'technicianQueueFilterTomorrow',
    'technicianQueueGoToDay',
    'technicianQueueItems',
    'technicianQueueNearestDay',
    'technicianQueueNothingScheduled',
    'technicianQueueSectionDoneToday',
    'technicianQueueSectionNow',
    'technicianQueueSectionToday',
    'technicianQueueSectionUnfinished',
    'technicianQueueSectionUpcoming',
    'technicianQueueShowing',
    'technicianQueueSummary',
    'technicianRampAllJobs',
    'technicianRampLater',
    'technicianRampNothingToday',
    'technicianRampNothingTodayBody',
    'technicianRampOnTheRamp',
    'technicianRampOverdue',
    'technicianRampResume',
    'technicianRampUnfinished',
    'technicianRampUpNext',
    'technicianSentForReview',
    'technicianSessionAddPhoto',
    'technicianSessionAddVideo',
    'technicianSessionAllAnswered',
    'technicianSessionAnswerLocked',
    'technicianSessionEvidenceRequired',
    'technicianSessionEvidenceStep',
    'technicianSessionFinish',
    'technicianSessionItemOf',
    'technicianSessionMarkPrompt',
    'technicianSessionNeedsDetail',
    'technicianSessionNeedsDetailBody',
    'technicianSessionNext',
    'technicianSessionNoPhoto',
    'technicianSessionNotesRequired',
    'technicianSessionOffline',
    'technicianSessionOpenItem',
    'technicianSessionPhotoCount',
    'technicianSessionPhotoRequired',
    'technicianSessionSectionOf',
    'technicianSessionSyncPending',
    'technicianSessionUseAsIs',
    'technicianSessionVideoCount',
    'technicianSessionVideoRequired',
    'technicianSignHere',
    'technicianSignInAccessLine',
    'technicianSignInOffline',
    'technicianSignInProofInspections',
    'technicianSignInProofOffline',
    'technicianSignInProofVerified',
    'technicianSignInUnsupportedStep',
    'technicianSignatureFailed',
    'technicianSignatureReadOnly',
    'technicianSignatureRequiredHelper',
    'technicianSigned',
    'technicianSignerHelper',
    'technicianSignerNameRequired',
    'technicianSummaryAddSignature',
    'technicianSummaryCapApplied',
    'technicianSummaryComplete',
    'technicianSummaryConflictNote',
    'technicianSummaryDraftScore',
    'technicianSummaryFix',
    'technicianSummaryFixItems',
    'technicianSummaryFixOneItem',
    'technicianSummaryGrade',
    'technicianSummaryItems',
    'technicianSummaryJobReference',
    'technicianSummaryNotGraded',
    'technicianSummaryPlate',
    'technicianSummaryReady',
    'technicianSummaryReadyBody',
    'technicianSummaryResolveConflict',
    'technicianSummaryResolveConflicts',
    'technicianSummaryReviewItems',
    'technicianSummarySafetyCap',
    'technicianSummaryVehicle',
    'technicianSyncAllClear',
    'technicianSyncChange',
    'technicianSyncChanges',
    'technicianSyncConflicts',
    'technicianSyncFailedBody',
    'technicianSyncFailedOpen',
    'technicianSyncFailedRetry',
    'technicianSyncJobSingle',
    'technicianSyncJobsCount',
    'technicianSyncNow',
    'technicianSyncOldest',
    'technicianSyncReview',
    'technicianSyncStateQueued',
    'technicianSyncStateWaiting',
    'technicianSyncTypeConsent',
    'technicianSyncTypeCustomer',
    'technicianSyncTypeEvidence',
    'technicianSyncTypeInspection',
    'technicianSyncTypeSignature',
    'technicianSyncTypeVehicle',
    'technicianSyncWaiting',
    'technicianVideoPause',
    'technicianVideoPlay',
  },
  'fr': <String>{
    'addVideo',
    'assignmentAccept',
    'assignmentDecline',
    'assignmentDeclineReason',
    'assignmentInvitation',
    'jobsAcknowledge',
    'jobsClose',
    'jobsHistory',
    'jobsReceiptReason',
    'jobsStatusClosed',
    'notification.JOB_ASSIGNED',
    'notification.JOB_CANCELLED',
    'notification.JOB_CLOSED',
    'notification.JOB_PUBLISHED',
    'notification.JOB_REASSIGNED',
    'notification.JOB_REJECTED',
    'notification.JOB_REOPENED',
    'notification.JOB_UNASSIGNED',
    'notification.assignment',
    'notification.reminder',
    'notification.review',
    'notification.system',
    'technicianAttachedDocument',
    'technicianBackToSummary',
    'technicianBayAllCaughtUp',
    'technicianBayApply',
    'technicianBayClear',
    'technicianBayDone',
    'technicianBayDoneLabel',
    'technicianBayDoneRow',
    'technicianBayDoneToday',
    'technicianBayEmptyBody',
    'technicianBayFilterDay',
    'technicianBayFilterStatus',
    'technicianBayFilterTitle',
    'technicianBayInProgress',
    'technicianBayInProgressLabel',
    'technicianBayItemsOf',
    'technicianBayJobsCount',
    'technicianBayLaterToday',
    'technicianBayLive',
    'technicianBayNext',
    'technicianBayNoCar',
    'technicianBayNoResults',
    'technicianBayScheduledCount',
    'technicianBaySearchHint',
    'technicianBaySearchLoaded',
    'technicianBayTitle',
    'technicianBayToStart',
    'technicianBayToStartLabel',
    'technicianChangesRequested',
    'technicianCompletedBody',
    'technicianCompletedErrorBody',
    'technicianCompletedTitle',
    'technicianConflictAlreadyResolved',
    'technicianConflictCannotReapply',
    'technicianConflictChanged',
    'technicianConflictChangedAgain',
    'technicianConflictCounter',
    'technicianConflictKeepMine',
    'technicianConflictKeepMineNote',
    'technicianConflictKept',
    'technicianConflictLater',
    'technicianConflictNext',
    'technicianConflictSingle',
    'technicianConflictTitle',
    'technicianConflictUseWorkshop',
    'technicianConflictWorkshop',
    'technicianConflictWorkshopNote',
    'technicianConflictYours',
    'technicianConsentStep',
    'technicianDeckCheckAction',
    'technicianDeckCheckItem',
    'technicianDeckContinueAction',
    'technicianDeckContinueItem',
    'technicianDeckEyebrow',
    'technicianDeckFinishJob',
    'technicianDeckNext',
    'technicianDeckOfflinePending',
    'technicianDeckSections',
    'technicianDeckSeeAll',
    'technicianDeckStatusLine',
    'technicianDeckSummaryAction',
    'technicianDeckThen',
    'technicianDeckTitle',
    'technicianDeleteEvidenceBody',
    'technicianEvidenceCaptionOptional',
    'technicianEvidenceChooseFile',
    'technicianEvidenceChooseGallery',
    'technicianEvidenceDeleted',
    'technicianEvidenceRecordVideo',
    'technicianEvidenceTakePhoto',
    'technicianInboxEmpty',
    'technicianInboxFallbackTitle',
    'technicianInboxHoursAgo',
    'technicianInboxJustNow',
    'technicianInboxLoadMore',
    'technicianInboxMarkRead',
    'technicianInboxMinutesAgo',
    'technicianInboxOffline',
    'technicianInboxTitle',
    'technicianInboxTodayAt',
    'technicianInboxUnread',
    'technicianItemAddDocument',
    'technicianItemAddPhoto',
    'technicianItemAddVideo',
    'technicianItemClose',
    'technicianItemEvidenceCount',
    'technicianItemEvidenceTitle',
    'technicianItemMoreDocsRequired',
    'technicianItemMoreOptions',
    'technicianItemMorePhotosRequired',
    'technicianItemMoreVideosRequired',
    'technicianItemOfflineSaved',
    'technicianItemRequiredCount',
    'technicianItemSaveNext',
    'technicianItemSavedInline',
    'technicianItemScore',
    'technicianItemSkip',
    'technicianItemUseSuggestion',
    'technicianJobAccept',
    'technicianJobAddPhoto',
    'technicianJobAllAnswered',
    'technicianJobChangesRequested',
    'technicianJobContinueWithoutPhoto',
    'technicianJobDecline',
    'technicianJobDeclineConfirm',
    'technicianJobDeclineJob',
    'technicianJobDeclineReasonRequired',
    'technicianJobEmptySection',
    'technicianJobInvitationTitle',
    'technicianJobJumpNext',
    'technicianJobLoading',
    'technicianJobOpenNext',
    'technicianJobOpenNextItem',
    'technicianJobPendingSync',
    'technicianJobPhotoMissing',
    'technicianJobReadOnly',
    'technicianJobReviewSignOff',
    'technicianJobSections',
    'technicianJobSummary',
    'technicianJobView',
    'technicianJobViewSummary',
    'technicianMarkPhotoAction',
    'technicianMarkPhotoDone',
    'technicianMarkPhotoHint',
    'technicianMarkPhotoRedo',
    'technicianMarkPhotoTitle',
    'technicianMarkupColorAmber',
    'technicianMarkupColorRed',
    'technicianMarkupColorWhite',
    'technicianMarkupLoading',
    'technicianQueueActionContinue',
    'technicianQueueActionFinish',
    'technicianQueueActionView',
    'technicianQueueCancelled',
    'technicianQueueClearFilters',
    'technicianQueueFilterAllDates',
    'technicianQueueFilterDates',
    'technicianQueueFilterPickDate',
    'technicianQueueFilterTomorrow',
    'technicianQueueGoToDay',
    'technicianQueueItems',
    'technicianQueueNearestDay',
    'technicianQueueNothingScheduled',
    'technicianQueueSectionDoneToday',
    'technicianQueueSectionNow',
    'technicianQueueSectionToday',
    'technicianQueueSectionUnfinished',
    'technicianQueueSectionUpcoming',
    'technicianQueueShowing',
    'technicianQueueSummary',
    'technicianRampAllJobs',
    'technicianRampLater',
    'technicianRampNothingToday',
    'technicianRampNothingTodayBody',
    'technicianRampOnTheRamp',
    'technicianRampOverdue',
    'technicianRampResume',
    'technicianRampUnfinished',
    'technicianRampUpNext',
    'technicianSentForReview',
    'technicianSessionAddPhoto',
    'technicianSessionAddVideo',
    'technicianSessionAllAnswered',
    'technicianSessionAnswerLocked',
    'technicianSessionEvidenceRequired',
    'technicianSessionEvidenceStep',
    'technicianSessionFinish',
    'technicianSessionItemOf',
    'technicianSessionMarkPrompt',
    'technicianSessionNeedsDetail',
    'technicianSessionNeedsDetailBody',
    'technicianSessionNext',
    'technicianSessionNoPhoto',
    'technicianSessionNotesRequired',
    'technicianSessionOffline',
    'technicianSessionOpenItem',
    'technicianSessionPhotoCount',
    'technicianSessionPhotoRequired',
    'technicianSessionSectionOf',
    'technicianSessionSyncPending',
    'technicianSessionUseAsIs',
    'technicianSessionVideoCount',
    'technicianSessionVideoRequired',
    'technicianSignHere',
    'technicianSignInAccessLine',
    'technicianSignInOffline',
    'technicianSignInProofInspections',
    'technicianSignInProofOffline',
    'technicianSignInProofVerified',
    'technicianSignInUnsupportedStep',
    'technicianSignatureFailed',
    'technicianSignatureReadOnly',
    'technicianSignatureRequiredHelper',
    'technicianSigned',
    'technicianSignerHelper',
    'technicianSignerNameRequired',
    'technicianSummaryAddSignature',
    'technicianSummaryCapApplied',
    'technicianSummaryComplete',
    'technicianSummaryConflictNote',
    'technicianSummaryDraftScore',
    'technicianSummaryFix',
    'technicianSummaryFixItems',
    'technicianSummaryFixOneItem',
    'technicianSummaryGrade',
    'technicianSummaryItems',
    'technicianSummaryJobReference',
    'technicianSummaryNotGraded',
    'technicianSummaryPlate',
    'technicianSummaryReady',
    'technicianSummaryReadyBody',
    'technicianSummaryResolveConflict',
    'technicianSummaryResolveConflicts',
    'technicianSummaryReviewItems',
    'technicianSummarySafetyCap',
    'technicianSummaryVehicle',
    'technicianSyncAllClear',
    'technicianSyncChange',
    'technicianSyncChanges',
    'technicianSyncConflicts',
    'technicianSyncFailedBody',
    'technicianSyncFailedOpen',
    'technicianSyncFailedRetry',
    'technicianSyncJobSingle',
    'technicianSyncJobsCount',
    'technicianSyncNow',
    'technicianSyncOldest',
    'technicianSyncReview',
    'technicianSyncStateQueued',
    'technicianSyncStateWaiting',
    'technicianSyncTypeConsent',
    'technicianSyncTypeCustomer',
    'technicianSyncTypeEvidence',
    'technicianSyncTypeInspection',
    'technicianSyncTypeSignature',
    'technicianSyncTypeVehicle',
    'technicianSyncWaiting',
    'technicianVideoPause',
    'technicianVideoPlay',
    'technicianWelcomeBack',
  },
};

const Map<String, Set<String>> _knownIdenticalDebtByLang =
    <String, Set<String>>{
      'ar': <String>{
        'noIssueObserved',
        'retry',
        'retryAction',
        'successSynced',
        'technicianDocumentGuide',
        'technicianEvidenceStateCapturing',
        'technicianEvidenceStateQueued',
        'technicianItemsAssessed',
        'technicianQueueItems',
        'technicianQueued',
        'technicianSyncOffline',
        'technicianUndo',
        'technicianVideo',
        'vehiclePhotoRetake',
      },
      'es': <String>{
        'major',
        'refresh',
        'technicianEvidenceStateFailed',
        'technicianEvidenceStateQueued',
        'technicianMarkupCircle',
        'technicianQueued',
        'technicianSyncOnline',
        'technicianSyncStateFailed',
        'technicianSyncTitle',
        'technicianUndo',
        'vehiclePhotoTitle',
      },
      'fr': <String>{
        'jobsNotificationsTab',
        'technicianSegmentAction',
        'technicianSegmentCause',
        'technicianSignature',
      },
    };

const Map<String, Set<String>> _identicalByDesignByLang = <String, Set<String>>{
  'ar': <String>{'emailLabel'},
  'es': <String>{
    'appTitle',
    'appTitleTechnician',
    'emailLabel',
    'technicianVideo',
  },
  'fr': <String>{'technicianPhoto', 'technicianScore'},
};

Map<String, dynamic> _loadBundle(String relativePath) {
  return jsonDecode(File(relativePath).readAsStringSync())
      as Map<String, dynamic>;
}

Map<String, String> _parseKeysFile(String path) {
  final source = File(path).readAsStringSync();
  final pattern = RegExp(
    r"static const\s+(\w+)\s*=\s*UiMessageKey\.\w+\(\s*'([^']+)'",
    multiLine: true,
  );
  return <String, String>{
    for (final m in pattern.allMatches(source)) m.group(1)!: m.group(2)!,
  };
}

Set<String> _referencedConstants(String prefix) {
  final pattern = RegExp('$prefix\\.([A-Za-z0-9_]+)');
  final names = <String>{};
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      for (final m in pattern.allMatches(entity.readAsStringSync())) {
        names.add(m.group(1)!);
      }
    }
  }
  return names;
}

bool _isProse(String value) {
  final stripped = value.replaceAll(RegExp(r'\{[^}]*\}'), '').trim();
  if (!RegExp(r'[A-Za-z]').hasMatch(stripped)) return false;
  if (stripped.contains('@')) return false;
  return stripped.contains(' ') || stripped.length >= 4;
}

void main() {
  const codes = <String>['en', 'ar', 'es', 'fr'];
  final bundles = <String, Map<String, dynamic>>{
    for (final code in codes)
      code: _loadBundle(
        '../../../server/src/main/resources/i18n/technician/$code.json',
      ),
  };
  final commonBundles = <String, Map<String, dynamic>>{
    for (final code in codes)
      code: _loadBundle(
        '../../../server/src/main/resources/i18n/common/$code.json',
      ),
  };
  final en = bundles['en']!;
  final commonEn = commonBundles['en']!;

  test('bundles parse, no orphans outside en, no empty values', () {
    final violations = <String>[];
    for (final code in codes) {
      expect(bundles[code], isNotEmpty, reason: '$code bundle empty');
      bundles[code]!.forEach((key, value) {
        if (value is! String || value.trim().isEmpty) {
          violations.add('$code technician: $key');
        }
        if (value is String && code != 'en' && !en.containsKey(key)) {
          violations.add('$code technician orphan: $key');
        }
      });
      commonBundles[code]!.forEach((key, value) {
        if (value is! String || value.trim().isEmpty) {
          violations.add('$code common: $key');
        }
        if (value is String && code != 'en' && !commonEn.containsKey(key)) {
          violations.add('$code common orphan: $key');
        }
      });
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('technician key sets match the frozen missing sets exactly', () {
    for (final code in const <String>['ar', 'es', 'fr']) {
      final missing = en.keys
          .where((k) => !bundles[code]!.containsKey(k))
          .toSet();
      expect(
        missing,
        _knownMissingByLang[code],
        reason:
            '$code missing-key set drifted from the T0 freeze. '
            'Translating keys shrinks it; new EN keys must land translated.',
      );
    }
  });

  test('referenced TechnicianKeys resolve in EN and known-missing only', () {
    final constants = _parseKeysFile(
      '../../packages/l10n/lib/src/ui_messages/keys/technician_keys.dart',
    );
    final missing = <String>[];
    for (final name in _referencedConstants('TechnicianKeys')) {
      final literal = constants[name];
      if (literal == null) {
        missing.add('$name: no such constant');
        continue;
      }
      if (!en.containsKey(literal)) {
        missing.add('$name ($literal): missing from technician en.json');
      }
    }
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('referenced prose keys read in their own language (technician)', () {
    final constants = _parseKeysFile(
      '../../packages/l10n/lib/src/ui_messages/keys/technician_keys.dart',
    );
    final referencedKeys = <String>{
      for (final name in _referencedConstants('TechnicianKeys'))
        if (constants[name] != null) constants[name]!,
    };
    for (final code in const <String>['ar', 'es', 'fr']) {
      final current = <String>{
        for (final key in referencedKeys)
          if (bundles[code]![key] != null &&
              bundles[code]![key] == en[key] &&
              _isProse(en[key] as String) &&
              !(_identicalByDesignByLang[code]?.contains(key) ?? false))
            key,
      };
      expect(
        current,
        _knownIdenticalDebtByLang[code],
        reason:
            '$code identical-to-English set drifted from the T0 freeze; '
            'translating a key must also remove it from the debt set.',
      );
    }
  });

  test('referenced CommonKeys resolve and read in their own language', () {
    final constants = _parseKeysFile(
      '../../packages/l10n/lib/src/ui_messages/keys/common_keys.dart',
    );
    final violations = <String>[];
    for (final name in _referencedConstants('CommonKeys')) {
      final key = constants[name];
      if (key == null) {
        violations.add('$name: no such constant in common_keys.dart');
        continue;
      }
      final english = commonEn[key];
      if (english == null) {
        violations.add('$key: missing from common en.json');
        continue;
      }
      for (final code in const <String>['ar', 'es', 'fr']) {
        final value = commonBundles[code]![key];
        if (value == null) {
          violations.add('$key: missing from common $code.json');
        } else if (_isProse(english as String) && value == english) {
          violations.add('$key: $code value identical to English');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('technician test message maps match the EN bundles exactly', () {
    final mapPattern = RegExp(
      r"Map<String,\s*String>\s+(\w+)\s*=\s*(?:const\s*)?\{([\s\S]*?)\};",
    );
    final entryPattern = RegExp(r"'([^']+)'\s*:\s*'([^']*)'");
    final violations = <String>[];
    for (final entity in Directory('test').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final mapMatch in mapPattern.allMatches(source)) {
        final entries = entryPattern.allMatches(mapMatch.group(2)!).toList();
        if (entries.length < 3) continue;
        for (final e in entries) {
          final key = e.group(1)!;
          final bundleValue = en[key] ?? commonEn[key];
          if (bundleValue != null && bundleValue != e.group(2)) {
            violations.add(
              '${entity.path} ${mapMatch.group(1)}: $key '
              'test="${e.group(2)}" bundle="$bundleValue"',
            );
          }
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
