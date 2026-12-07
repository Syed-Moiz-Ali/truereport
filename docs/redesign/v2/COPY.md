# Pit Lane — Copy & Localization Contract (Bay Board)

- **Tone**: Plain, specific, human, active voice, user's words. No marketing inside tools.
- **Vocabulary**: Bay, Live, Later today, Done today, Sections, Item, Result, Evidence, More options, Handover, Sync queue, Conflict.
- **Numbers**: Always with a unit (`"12 of 30"`, `"3/5"`).
- **Keys**: Reuse existing `TechnicianKeys` where the meaning is unchanged. New keys for J2/J4/J5 follow `technician*` naming and must be added to `technician_keys.dart`, server `en.json`, and server `ar.json` additively:
  - `bayTitle`, `bayLaterToday`, `bayDoneToday`, `bayLive`
  - `technicianBayItemsOf`, `technicianBayDoneRow`, `technicianBayToStartLabel`, `technicianBayInProgressLabel`, `technicianBayDoneLabel`, `technicianBayLive`, `technicianBayNext`, `technicianBayJobsCount`, `technicianBayEmptyBody`
  - `sectionBoardTitle`, `sectionFraction`
  - `itemSheetEyebrow`, `itemSheetMoreOptions`, `itemSheetIssueDetails`, `itemSheetEvidence`, `itemSheetSaveNext`, `jobNextItem`
  - `technicianSignInOffline`, `technicianSignInAccessLine`, `technicianSignInProofInspections`, `technicianSignInProofOffline`, `technicianSignInProofVerified`, `technicianSignInUnsupportedStep`
  - `technicianJobSections`, `technicianJobOpenNext`, `technicianJobJumpNext`, `technicianJobReviewSignOff`, `technicianJobAllAnswered`, `technicianJobReadOnly`, `technicianJobChangesRequested`, `technicianJobView`, `technicianJobPendingSync`, `technicianJobPhotoMissing`, `technicianJobAddPhoto`, `technicianJobContinueWithoutPhoto`, `technicianJobInvitationTitle`, `technicianJobAccept`, `technicianJobDecline`, `technicianJobDeclineConfirm`, `technicianJobEmptySection`, `technicianJobLoading`, `technicianJobSummary`, `technicianJobViewSummary`, `technicianJobOpenNextItem`, `technicianJobDeclineJob`, `technicianJobDeclineReasonRequired`
  - `technicianItemMoreOptions`, `technicianItemSkip`, `technicianItemSaveNext`, `technicianItemClose`, `technicianItemUseSuggestion`, `technicianItemSavedInline`, `technicianItemOfflineSaved`, `technicianItemScore`, `technicianItemNotesEnglish`, `technicianItemNotesArabic`, `technicianItemEvidenceTitle`, `technicianItemRequiredCount`, `technicianItemEvidenceCount`, `technicianItemAddPhoto`, `technicianItemAddVideo`, `technicianItemAddDocument`, `technicianItemMorePhotosRequired`, `technicianItemMoreVideosRequired`, `technicianItemMoreDocsRequired`, `technicianEvidenceCaptionOptional`, `technicianEvidenceChooseGallery`, `technicianEvidenceChooseFile`, `technicianEvidenceTakePhoto`, `technicianEvidenceRecordVideo`, `technicianMarkupColorRed`, `technicianMarkupColorAmber`, `technicianMarkupColorWhite`, `technicianMarkupLoading`, `technicianAttachedDocument`, `technicianVideoPlay`, `technicianVideoPause`, `technicianMarkPhotoTitle`, `technicianMarkPhotoHint`, `technicianMarkPhotoAction`, `technicianMarkPhotoDone`, `technicianMarkPhotoRedo`
  - `technicianSummaryFix`, `technicianSummaryFixOneItem`, `technicianSummaryFixItems`, `technicianSummaryResolveConflict`, `technicianSummaryReady`, `technicianSummarySafetyCap`, `technicianSummaryNotGraded`, `technicianSummaryDraftScore`, `technicianSummaryGrade`, `technicianSummaryJobReference`, `technicianSummaryVehicle`, `technicianSummaryPlate`, `technicianSummaryItems`, `technicianSummaryConflictNote`
  - `technicianSignerHelper`, `technicianSignatureRequiredHelper`, `technicianSigned`, `technicianSignatureFailed`, `technicianCompletedTitle`, `technicianCompletedBody`, `technicianSentForReview`
  - `technicianSyncChanges`, `technicianSyncWaiting`, `technicianSyncOldest`, `technicianSyncNow`, `technicianSyncAllClear`, `technicianSyncConflicts`, `technicianSyncReview`, `technicianSyncTypeInspection`, `technicianSyncTypeEvidence`, `technicianSyncTypeVehicle`, `technicianSyncTypeCustomer`, `technicianSyncTypeConsent`, `technicianSyncTypeSignature`, `technicianSyncStateWaiting`, `technicianSyncStateQueued`, `technicianSyncFailedOpen`, `technicianSyncFailedRetry`, `technicianSyncFailedBody`, `technicianConflictTitle`, `technicianConflictWorkshop`, `technicianConflictYours`, `technicianConflictChanged`, `technicianConflictUseWorkshop`, `technicianConflictKeepMine`, `technicianConflictLater`, `technicianConflictNext`, `technicianConflictAlreadyResolved`, `technicianConflictWorkshopNote`
  - `technicianInboxTitle`, `technicianInboxUnread`, `technicianInboxEmpty`, `technicianInboxMarkRead`, `technicianInboxOffline`, `technicianInboxFallbackTitle`, `technicianInboxTodayAt`, `technicianInboxHoursAgo`, `technicianInboxMinutesAgo`, `technicianInboxJustNow`, `notification.assignment`, `notification.reminder`, `notification.system`, `notification.review`, `technicianCompletedErrorBody`
  Never rename or delete a key until the screen using it is replaced.
- **Formats**:
  - Time: `"09:00"`, `"Today, 1:00 PM"`, `"Wed 12 Mar"`, `"2h ago"`
  - Progress: `"12 of 30"`, `"3/5"`
  - Plate: `"AUD-354626"` (always LTR, uppercase)
  - Forbidden: ISO dates, raw enums (`PENDING_REVIEW`, `APPLIED`), hardcoded `GST`, HTTP status codes.
- **Arabic / RTL**:
  - Real Arabic, not transliteration. Allow 30–40% horizontal expansion.
  - Never call `.toUpperCase()` on served copy.
  - Isolate tabular numbers, fractions, and plates with `Directionality(textDirection: TextDirection.ltr)`.
