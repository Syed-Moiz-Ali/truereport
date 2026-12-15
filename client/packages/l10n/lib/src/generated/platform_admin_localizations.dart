import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'platform_admin_localizations_ar.dart';
import 'platform_admin_localizations_en.dart';
import 'platform_admin_localizations_es.dart';
import 'platform_admin_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of PlatformAdminLocalizations
/// returned by `PlatformAdminLocalizations.of(context)`.
///
/// Applications need to include `PlatformAdminLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/platform_admin_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: PlatformAdminLocalizations.localizationsDelegates,
///   supportedLocales: PlatformAdminLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the PlatformAdminLocalizations.supportedLocales
/// property.
abstract class PlatformAdminLocalizations {
  PlatformAdminLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static PlatformAdminLocalizations? of(BuildContext context) {
    return Localizations.of<PlatformAdminLocalizations>(context, PlatformAdminLocalizations);
  }

  static const LocalizationsDelegate<PlatformAdminLocalizations> delegate = _PlatformAdminLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('es'),
    Locale('fr')
  ];

  /// No description provided for @activityActionCategoryCreated.
  ///
  /// In en, this message translates to:
  /// **'Category created'**
  String get activityActionCategoryCreated;

  /// No description provided for @activityActionContentGenerationCancelled.
  ///
  /// In en, this message translates to:
  /// **'Content generation cancelled'**
  String get activityActionContentGenerationCancelled;

  /// No description provided for @activityActionContentTranslationsGenerated.
  ///
  /// In en, this message translates to:
  /// **'Content translations generated'**
  String get activityActionContentTranslationsGenerated;

  /// No description provided for @activityActionCreateCategory.
  ///
  /// In en, this message translates to:
  /// **'Category created'**
  String get activityActionCreateCategory;

  /// No description provided for @activityActionDocumentTypeCreated.
  ///
  /// In en, this message translates to:
  /// **'Document type created'**
  String get activityActionDocumentTypeCreated;

  /// No description provided for @activityActionDocumentTypeReordered.
  ///
  /// In en, this message translates to:
  /// **'Document types reordered'**
  String get activityActionDocumentTypeReordered;

  /// No description provided for @activityActionDocumentTypeRetired.
  ///
  /// In en, this message translates to:
  /// **'Document type retired'**
  String get activityActionDocumentTypeRetired;

  /// No description provided for @activityActionDocumentTypeUpdated.
  ///
  /// In en, this message translates to:
  /// **'Document type updated'**
  String get activityActionDocumentTypeUpdated;

  /// No description provided for @activityActionJobApproved.
  ///
  /// In en, this message translates to:
  /// **'Job approved'**
  String get activityActionJobApproved;

  /// No description provided for @activityActionJobAssigned.
  ///
  /// In en, this message translates to:
  /// **'Job assigned'**
  String get activityActionJobAssigned;

  /// No description provided for @activityActionJobCancelled.
  ///
  /// In en, this message translates to:
  /// **'Job cancelled'**
  String get activityActionJobCancelled;

  /// No description provided for @activityActionJobCompleted.
  ///
  /// In en, this message translates to:
  /// **'Job completed'**
  String get activityActionJobCompleted;

  /// No description provided for @activityActionJobCreated.
  ///
  /// In en, this message translates to:
  /// **'Job created'**
  String get activityActionJobCreated;

  /// No description provided for @activityActionJobEvidenceDeleted.
  ///
  /// In en, this message translates to:
  /// **'Job evidence deleted'**
  String get activityActionJobEvidenceDeleted;

  /// No description provided for @activityActionJobPublished.
  ///
  /// In en, this message translates to:
  /// **'Job published'**
  String get activityActionJobPublished;

  /// No description provided for @activityActionJobRejected.
  ///
  /// In en, this message translates to:
  /// **'Job rejected'**
  String get activityActionJobRejected;

  /// No description provided for @activityActionJobResultProjected.
  ///
  /// In en, this message translates to:
  /// **'Job result projected'**
  String get activityActionJobResultProjected;

  /// No description provided for @activityActionJobSigned.
  ///
  /// In en, this message translates to:
  /// **'Job signed'**
  String get activityActionJobSigned;

  /// No description provided for @activityActionJobUnpublished.
  ///
  /// In en, this message translates to:
  /// **'Job unpublished'**
  String get activityActionJobUnpublished;

  /// No description provided for @activityActionJobUpdated.
  ///
  /// In en, this message translates to:
  /// **'Job updated'**
  String get activityActionJobUpdated;

  /// No description provided for @activityActionLanguageDeleted.
  ///
  /// In en, this message translates to:
  /// **'Language deleted'**
  String get activityActionLanguageDeleted;

  /// No description provided for @activityActionLanguagePublished.
  ///
  /// In en, this message translates to:
  /// **'Language published'**
  String get activityActionLanguagePublished;

  /// No description provided for @activityActionLogin2faRequired.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication required'**
  String get activityActionLogin2faRequired;

  /// No description provided for @activityActionLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed'**
  String get activityActionLoginFailed;

  /// No description provided for @activityActionLoginLocked.
  ///
  /// In en, this message translates to:
  /// **'Sign-in locked'**
  String get activityActionLoginLocked;

  /// No description provided for @activityActionLogout.
  ///
  /// In en, this message translates to:
  /// **'Signed out'**
  String get activityActionLogout;

  /// No description provided for @activityActionLogoutAll.
  ///
  /// In en, this message translates to:
  /// **'Signed out of all devices'**
  String get activityActionLogoutAll;

  /// No description provided for @activityActionMasterCategoryCreated.
  ///
  /// In en, this message translates to:
  /// **'Category created'**
  String get activityActionMasterCategoryCreated;

  /// No description provided for @activityActionMasterCategoryReordered.
  ///
  /// In en, this message translates to:
  /// **'Categories reordered'**
  String get activityActionMasterCategoryReordered;

  /// No description provided for @activityActionMasterCategoryRetired.
  ///
  /// In en, this message translates to:
  /// **'Category retired'**
  String get activityActionMasterCategoryRetired;

  /// No description provided for @activityActionMasterCategoryUpdated.
  ///
  /// In en, this message translates to:
  /// **'Category updated'**
  String get activityActionMasterCategoryUpdated;

  /// No description provided for @activityActionMasterDropdownCreated.
  ///
  /// In en, this message translates to:
  /// **'Dropdown created'**
  String get activityActionMasterDropdownCreated;

  /// No description provided for @activityActionMasterDropdownValueCreated.
  ///
  /// In en, this message translates to:
  /// **'Dropdown value created'**
  String get activityActionMasterDropdownValueCreated;

  /// No description provided for @activityActionMasterEquipmentCreated.
  ///
  /// In en, this message translates to:
  /// **'Equipment created'**
  String get activityActionMasterEquipmentCreated;

  /// No description provided for @activityActionMasterGuideImageRetired.
  ///
  /// In en, this message translates to:
  /// **'Guide image retired'**
  String get activityActionMasterGuideImageRetired;

  /// No description provided for @activityActionMasterGuideImageUploaded.
  ///
  /// In en, this message translates to:
  /// **'Guide image uploaded'**
  String get activityActionMasterGuideImageUploaded;

  /// No description provided for @activityActionMasterItemCreated.
  ///
  /// In en, this message translates to:
  /// **'Item created'**
  String get activityActionMasterItemCreated;

  /// No description provided for @activityActionMasterItemDraftCreated.
  ///
  /// In en, this message translates to:
  /// **'Item draft created'**
  String get activityActionMasterItemDraftCreated;

  /// No description provided for @activityActionMasterItemEvidenceRulesUpdated.
  ///
  /// In en, this message translates to:
  /// **'Item evidence rules updated'**
  String get activityActionMasterItemEvidenceRulesUpdated;

  /// No description provided for @activityActionMasterItemIssueFieldsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Item issue fields updated'**
  String get activityActionMasterItemIssueFieldsUpdated;

  /// No description provided for @activityActionMasterItemMeasurementBandsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Item measurement bands updated'**
  String get activityActionMasterItemMeasurementBandsUpdated;

  /// No description provided for @activityActionMasterItemMetadataUpdated.
  ///
  /// In en, this message translates to:
  /// **'Item metadata updated'**
  String get activityActionMasterItemMetadataUpdated;

  /// No description provided for @activityActionMasterItemPublished.
  ///
  /// In en, this message translates to:
  /// **'Item published'**
  String get activityActionMasterItemPublished;

  /// No description provided for @activityActionMasterItemRetired.
  ///
  /// In en, this message translates to:
  /// **'Item retired'**
  String get activityActionMasterItemRetired;

  /// No description provided for @activityActionMasterItemRulesUpdated.
  ///
  /// In en, this message translates to:
  /// **'Item rules updated'**
  String get activityActionMasterItemRulesUpdated;

  /// No description provided for @activityActionMasterReasonCreated.
  ///
  /// In en, this message translates to:
  /// **'Reason created'**
  String get activityActionMasterReasonCreated;

  /// No description provided for @activityActionMasterTranslationUpdated.
  ///
  /// In en, this message translates to:
  /// **'Translation updated'**
  String get activityActionMasterTranslationUpdated;

  /// No description provided for @activityActionOptionSetCreated.
  ///
  /// In en, this message translates to:
  /// **'Option set created'**
  String get activityActionOptionSetCreated;

  /// No description provided for @activityActionOptionSetRetired.
  ///
  /// In en, this message translates to:
  /// **'Option set retired'**
  String get activityActionOptionSetRetired;

  /// No description provided for @activityActionOptionSetUpdated.
  ///
  /// In en, this message translates to:
  /// **'Option set updated'**
  String get activityActionOptionSetUpdated;

  /// No description provided for @activityActionOptionValueCreated.
  ///
  /// In en, this message translates to:
  /// **'Option value created'**
  String get activityActionOptionValueCreated;

  /// No description provided for @activityActionOptionValueRetired.
  ///
  /// In en, this message translates to:
  /// **'Option value retired'**
  String get activityActionOptionValueRetired;

  /// No description provided for @activityActionOptionValueUpdated.
  ///
  /// In en, this message translates to:
  /// **'Option value updated'**
  String get activityActionOptionValueUpdated;

  /// No description provided for @activityActionPublicLinkRevoked.
  ///
  /// In en, this message translates to:
  /// **'Public link revoked'**
  String get activityActionPublicLinkRevoked;

  /// No description provided for @activityActionPublicLinkRotated.
  ///
  /// In en, this message translates to:
  /// **'Public link rotated'**
  String get activityActionPublicLinkRotated;

  /// No description provided for @activityActionPublishItem.
  ///
  /// In en, this message translates to:
  /// **'Item published'**
  String get activityActionPublishItem;

  /// No description provided for @activityActionRefreshReuseDetected.
  ///
  /// In en, this message translates to:
  /// **'Token reuse detected'**
  String get activityActionRefreshReuseDetected;

  /// No description provided for @activityActionReportDocumentRetried.
  ///
  /// In en, this message translates to:
  /// **'Report document retried'**
  String get activityActionReportDocumentRetried;

  /// No description provided for @activityActionTemplateCategoriesReplaced.
  ///
  /// In en, this message translates to:
  /// **'Template categories updated'**
  String get activityActionTemplateCategoriesReplaced;

  /// No description provided for @activityActionTemplateCreated.
  ///
  /// In en, this message translates to:
  /// **'Template created'**
  String get activityActionTemplateCreated;

  /// No description provided for @activityActionTemplateDraftCreated.
  ///
  /// In en, this message translates to:
  /// **'Template draft created'**
  String get activityActionTemplateDraftCreated;

  /// No description provided for @activityActionTemplateItemsReplaced.
  ///
  /// In en, this message translates to:
  /// **'Template items updated'**
  String get activityActionTemplateItemsReplaced;

  /// No description provided for @activityActionTemplatePublishRejected.
  ///
  /// In en, this message translates to:
  /// **'Template publish rejected'**
  String get activityActionTemplatePublishRejected;

  /// No description provided for @activityActionTemplatePublishRequested.
  ///
  /// In en, this message translates to:
  /// **'Template publish requested'**
  String get activityActionTemplatePublishRequested;

  /// No description provided for @activityActionTemplatePublished.
  ///
  /// In en, this message translates to:
  /// **'Template published'**
  String get activityActionTemplatePublished;

  /// No description provided for @activityActionTemplateRetired.
  ///
  /// In en, this message translates to:
  /// **'Template retired'**
  String get activityActionTemplateRetired;

  /// No description provided for @activityActionTemplateUpdated.
  ///
  /// In en, this message translates to:
  /// **'Template updated'**
  String get activityActionTemplateUpdated;

  /// No description provided for @activityActionTotpConfirmFailed.
  ///
  /// In en, this message translates to:
  /// **'Two-factor confirmation failed'**
  String get activityActionTotpConfirmFailed;

  /// No description provided for @activityActionTotpEnabled.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication enabled'**
  String get activityActionTotpEnabled;

  /// No description provided for @activityActionTotpEnrollmentStarted.
  ///
  /// In en, this message translates to:
  /// **'Two-factor enrollment started'**
  String get activityActionTotpEnrollmentStarted;

  /// No description provided for @activityActionTotpFailed.
  ///
  /// In en, this message translates to:
  /// **'Two-factor verification failed'**
  String get activityActionTotpFailed;

  /// No description provided for @activityActionTotpLocked.
  ///
  /// In en, this message translates to:
  /// **'Two-factor locked'**
  String get activityActionTotpLocked;

  /// No description provided for @activityActionTotpRecoveryCodesRegenerated.
  ///
  /// In en, this message translates to:
  /// **'Recovery codes regenerated'**
  String get activityActionTotpRecoveryCodesRegenerated;

  /// No description provided for @activityActionTotpRecoverySucceeded.
  ///
  /// In en, this message translates to:
  /// **'Recovery code accepted'**
  String get activityActionTotpRecoverySucceeded;

  /// No description provided for @activityActionTotpSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Two-factor verification succeeded'**
  String get activityActionTotpSucceeded;

  /// No description provided for @activityActionUiMessagesGenerated.
  ///
  /// In en, this message translates to:
  /// **'UI messages generated'**
  String get activityActionUiMessagesGenerated;

  /// No description provided for @activityActionUiMessagesGenerationCancelled.
  ///
  /// In en, this message translates to:
  /// **'UI message generation cancelled'**
  String get activityActionUiMessagesGenerationCancelled;

  /// No description provided for @activityActionUiMessagesReviewApproved.
  ///
  /// In en, this message translates to:
  /// **'UI message review approved'**
  String get activityActionUiMessagesReviewApproved;

  /// No description provided for @activityActionUiMessagesReviewSaved.
  ///
  /// In en, this message translates to:
  /// **'UI message review saved'**
  String get activityActionUiMessagesReviewSaved;

  /// No description provided for @activityActionWorkshopDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Workshop deactivated'**
  String get activityActionWorkshopDeactivated;

  /// No description provided for @activityActionWorkshopReactivated.
  ///
  /// In en, this message translates to:
  /// **'Workshop reactivated'**
  String get activityActionWorkshopReactivated;

  /// No description provided for @activityActionWorkshopRegistered.
  ///
  /// In en, this message translates to:
  /// **'Workshop registered'**
  String get activityActionWorkshopRegistered;

  /// No description provided for @activityActionWorkshopUpdated.
  ///
  /// In en, this message translates to:
  /// **'Workshop updated'**
  String get activityActionWorkshopUpdated;

  /// No description provided for @activityEntityCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get activityEntityCategory;

  /// No description provided for @activityEntityDocumentType.
  ///
  /// In en, this message translates to:
  /// **'Document type'**
  String get activityEntityDocumentType;

  /// No description provided for @activityEntityDropdown.
  ///
  /// In en, this message translates to:
  /// **'Dropdown'**
  String get activityEntityDropdown;

  /// No description provided for @activityEntityDropdownValue.
  ///
  /// In en, this message translates to:
  /// **'Dropdown value'**
  String get activityEntityDropdownValue;

  /// No description provided for @activityEntityEquipment.
  ///
  /// In en, this message translates to:
  /// **'Equipment'**
  String get activityEntityEquipment;

  /// No description provided for @activityEntityGuideImage.
  ///
  /// In en, this message translates to:
  /// **'Guide image'**
  String get activityEntityGuideImage;

  /// No description provided for @activityEntityItem.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get activityEntityItem;

  /// No description provided for @activityEntityJob.
  ///
  /// In en, this message translates to:
  /// **'Job'**
  String get activityEntityJob;

  /// No description provided for @activityEntityLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get activityEntityLanguage;

  /// No description provided for @activityEntityMasterItem.
  ///
  /// In en, this message translates to:
  /// **'Master item'**
  String get activityEntityMasterItem;

  /// No description provided for @activityEntityMasterItemVersion.
  ///
  /// In en, this message translates to:
  /// **'Master item version'**
  String get activityEntityMasterItemVersion;

  /// No description provided for @activityEntityMasterTemplate.
  ///
  /// In en, this message translates to:
  /// **'Master template'**
  String get activityEntityMasterTemplate;

  /// No description provided for @activityEntityOptionSet.
  ///
  /// In en, this message translates to:
  /// **'Option set'**
  String get activityEntityOptionSet;

  /// No description provided for @activityEntityOptionValue.
  ///
  /// In en, this message translates to:
  /// **'Option value'**
  String get activityEntityOptionValue;

  /// No description provided for @activityEntityReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get activityEntityReason;

  /// No description provided for @activityEntityTemplate.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get activityEntityTemplate;

  /// No description provided for @activityEntityTemplateVersion.
  ///
  /// In en, this message translates to:
  /// **'Template version'**
  String get activityEntityTemplateVersion;

  /// No description provided for @activityEntityUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get activityEntityUser;

  /// No description provided for @activityEntityWorkshop.
  ///
  /// In en, this message translates to:
  /// **'Workshop'**
  String get activityEntityWorkshop;

  /// No description provided for @activityReasonExpansion.
  ///
  /// In en, this message translates to:
  /// **'Expansion'**
  String get activityReasonExpansion;

  /// No description provided for @activityReasonInitialSetup.
  ///
  /// In en, this message translates to:
  /// **'Initial setup'**
  String get activityReasonInitialSetup;

  /// No description provided for @activityReasonInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid code'**
  String get activityReasonInvalidCode;

  /// No description provided for @activityReasonInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Invalid credentials'**
  String get activityReasonInvalidCredentials;

  /// No description provided for @activityReasonLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get activityReasonLocked;

  /// No description provided for @activityReasonManualCorrection.
  ///
  /// In en, this message translates to:
  /// **'Manual correction'**
  String get activityReasonManualCorrection;

  /// No description provided for @activityReasonPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get activityReasonPublish;

  /// No description provided for @activityReasonRotatedTokenReused.
  ///
  /// In en, this message translates to:
  /// **'Rotated token reused'**
  String get activityReasonRotatedTokenReused;

  /// No description provided for @activityRolePlatformAdmin.
  ///
  /// In en, this message translates to:
  /// **'Platform Admin'**
  String get activityRolePlatformAdmin;

  /// No description provided for @activityRoleTechnician.
  ///
  /// In en, this message translates to:
  /// **'Technician'**
  String get activityRoleTechnician;

  /// No description provided for @activityRoleWorkshopAdmin.
  ///
  /// In en, this message translates to:
  /// **'Workshop Admin'**
  String get activityRoleWorkshopAdmin;

  /// No description provided for @addStaffHelperTemporaryPassword.
  ///
  /// In en, this message translates to:
  /// **'The workshop administrator signs in with this password and can change it later in Settings.'**
  String get addStaffHelperTemporaryPassword;

  /// No description provided for @addStaffRoleAdminDescription.
  ///
  /// In en, this message translates to:
  /// **'Workshop Admins manage staff, templates, and workshop settings.'**
  String get addStaffRoleAdminDescription;

  /// No description provided for @addStaffRoleTechnicianDescription.
  ///
  /// In en, this message translates to:
  /// **'Technicians carry out inspections and submit reports.'**
  String get addStaffRoleTechnicianDescription;

  /// Source JSON key "alert.translation.incomplete" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{language} translation incomplete'**
  String alertTranslationIncomplete(String language);

  /// No description provided for @alertVersionImmutable.
  ///
  /// In en, this message translates to:
  /// **'Published versions are immutable. Create a draft to edit.'**
  String get alertVersionImmutable;

  /// No description provided for @approvalsAdded.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get approvalsAdded;

  /// No description provided for @approvalsDiffFirst.
  ///
  /// In en, this message translates to:
  /// **'First published version — everything below is new.'**
  String get approvalsDiffFirst;

  /// Source JSON key "approvals.diffSummary" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{added} added · {removed} removed · {renamed} renamed · {reordered} reordered'**
  String approvalsDiffSummary(String added, String removed, String renamed, String reordered);

  /// No description provided for @approvalsDiffTitle.
  ///
  /// In en, this message translates to:
  /// **'Changes vs published version'**
  String get approvalsDiffTitle;

  /// No description provided for @approvalsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'When a platform admin submits a template version for publishing, it appears here for a second admin to review.'**
  String get approvalsEmptyBody;

  /// No description provided for @approvalsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing waiting for approval'**
  String get approvalsEmptyTitle;

  /// Source JSON key "approvals.pending" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Pending approval ({count})'**
  String approvalsPending(String count);

  /// Source JSON key "approvals.pendingCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} pending'**
  String approvalsPendingCount(String count);

  /// No description provided for @approvalsRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get approvalsRemoved;

  /// No description provided for @approvalsRenamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed'**
  String get approvalsRenamed;

  /// No description provided for @approvalsReordered.
  ///
  /// In en, this message translates to:
  /// **'Reordered'**
  String get approvalsReordered;

  /// No description provided for @approvalsSelfSubmitted.
  ///
  /// In en, this message translates to:
  /// **'You submitted this version. Another platform admin must approve it.'**
  String get approvalsSelfSubmitted;

  /// Source JSON key "approvals.submittedBy" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Submitted by {name}'**
  String approvalsSubmittedBy(String name);

  /// No description provided for @approvalsTitle.
  ///
  /// In en, this message translates to:
  /// **'Approvals'**
  String get approvalsTitle;

  /// No description provided for @auditActionDocumentTypeCreated.
  ///
  /// In en, this message translates to:
  /// **'Document type created'**
  String get auditActionDocumentTypeCreated;

  /// No description provided for @auditActionDocumentTypeRetired.
  ///
  /// In en, this message translates to:
  /// **'Document type retired'**
  String get auditActionDocumentTypeRetired;

  /// No description provided for @auditActionItemPublished.
  ///
  /// In en, this message translates to:
  /// **'Item published'**
  String get auditActionItemPublished;

  /// No description provided for @auditActionMasterCategoryCreated.
  ///
  /// In en, this message translates to:
  /// **'Master category created'**
  String get auditActionMasterCategoryCreated;

  /// No description provided for @auditActionMasterCategoryRetired.
  ///
  /// In en, this message translates to:
  /// **'Master category retired'**
  String get auditActionMasterCategoryRetired;

  /// No description provided for @auditActionMasterItemCreated.
  ///
  /// In en, this message translates to:
  /// **'Master item created'**
  String get auditActionMasterItemCreated;

  /// No description provided for @auditActionMasterItemDraftCreated.
  ///
  /// In en, this message translates to:
  /// **'Master item draft created'**
  String get auditActionMasterItemDraftCreated;

  /// No description provided for @auditActionMasterItemEvidenceRulesUpdated.
  ///
  /// In en, this message translates to:
  /// **'Master item evidence rules updated'**
  String get auditActionMasterItemEvidenceRulesUpdated;

  /// No description provided for @auditActionMasterItemIssueFieldsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Master item issue fields updated'**
  String get auditActionMasterItemIssueFieldsUpdated;

  /// No description provided for @auditActionMasterItemMeasurementBandsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Master item measurement bands updated'**
  String get auditActionMasterItemMeasurementBandsUpdated;

  /// No description provided for @auditActionMasterItemMetadataUpdated.
  ///
  /// In en, this message translates to:
  /// **'Master item metadata updated'**
  String get auditActionMasterItemMetadataUpdated;

  /// No description provided for @auditActionMasterItemPublished.
  ///
  /// In en, this message translates to:
  /// **'Master item published'**
  String get auditActionMasterItemPublished;

  /// No description provided for @auditActionMasterItemRetired.
  ///
  /// In en, this message translates to:
  /// **'Master item retired'**
  String get auditActionMasterItemRetired;

  /// No description provided for @auditActionOptionSetUpdated.
  ///
  /// In en, this message translates to:
  /// **'Option set updated'**
  String get auditActionOptionSetUpdated;

  /// No description provided for @auditActionTemplateCreated.
  ///
  /// In en, this message translates to:
  /// **'Template created'**
  String get auditActionTemplateCreated;

  /// No description provided for @auditActionTemplatePublishRejected.
  ///
  /// In en, this message translates to:
  /// **'Template publish rejected'**
  String get auditActionTemplatePublishRejected;

  /// No description provided for @auditActionTemplatePublishRequested.
  ///
  /// In en, this message translates to:
  /// **'Template publish requested'**
  String get auditActionTemplatePublishRequested;

  /// No description provided for @auditActionTemplatePublished.
  ///
  /// In en, this message translates to:
  /// **'Template published'**
  String get auditActionTemplatePublished;

  /// No description provided for @auditActionTemplateRetired.
  ///
  /// In en, this message translates to:
  /// **'Template retired'**
  String get auditActionTemplateRetired;

  /// No description provided for @auditActionTranslationUpserted.
  ///
  /// In en, this message translates to:
  /// **'Translation upserted'**
  String get auditActionTranslationUpserted;

  /// No description provided for @auditActionWorkshopCreated.
  ///
  /// In en, this message translates to:
  /// **'Workshop created'**
  String get auditActionWorkshopCreated;

  /// No description provided for @auditActionWorkshopDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Workshop deactivated'**
  String get auditActionWorkshopDeactivated;

  /// No description provided for @auditActionWorkshopReactivated.
  ///
  /// In en, this message translates to:
  /// **'Workshop reactivated'**
  String get auditActionWorkshopReactivated;

  /// No description provided for @auditActionWorkshopRegistered.
  ///
  /// In en, this message translates to:
  /// **'Workshop registered'**
  String get auditActionWorkshopRegistered;

  /// No description provided for @auditActionWorkshopUpdated.
  ///
  /// In en, this message translates to:
  /// **'Workshop updated'**
  String get auditActionWorkshopUpdated;

  /// No description provided for @auditAllActions.
  ///
  /// In en, this message translates to:
  /// **'All actions'**
  String get auditAllActions;

  /// No description provided for @auditAllRoles.
  ///
  /// In en, this message translates to:
  /// **'All roles'**
  String get auditAllRoles;

  /// No description provided for @auditAllTypes.
  ///
  /// In en, this message translates to:
  /// **'All types'**
  String get auditAllTypes;

  /// No description provided for @auditAnyDate.
  ///
  /// In en, this message translates to:
  /// **'Any date'**
  String get auditAnyDate;

  /// No description provided for @auditDateClear.
  ///
  /// In en, this message translates to:
  /// **'Clear date'**
  String get auditDateClear;

  /// No description provided for @auditDateRangeError.
  ///
  /// In en, this message translates to:
  /// **'To date must be on or after From date.'**
  String get auditDateRangeError;

  /// No description provided for @auditDetailId.
  ///
  /// In en, this message translates to:
  /// **'ID'**
  String get auditDetailId;

  /// No description provided for @auditDetailsHide.
  ///
  /// In en, this message translates to:
  /// **'Hide details'**
  String get auditDetailsHide;

  /// No description provided for @auditDetailsView.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get auditDetailsView;

  /// No description provided for @auditEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Try clearing the filters to see more events.'**
  String get auditEmptyBody;

  /// No description provided for @auditEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No events match these filters'**
  String get auditEmptyTitle;

  /// No description provided for @auditExportButton.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get auditExportButton;

  /// No description provided for @auditExportEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to export'**
  String get auditExportEmpty;

  /// Source JSON key "auditExportedToast" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Downloaded {filename}'**
  String auditExportedToast(String filename);

  /// No description provided for @auditMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get auditMetadata;

  /// No description provided for @auditReasonCustomerRequest.
  ///
  /// In en, this message translates to:
  /// **'Customer request'**
  String get auditReasonCustomerRequest;

  /// No description provided for @auditReasonExpansion.
  ///
  /// In en, this message translates to:
  /// **'Expansion'**
  String get auditReasonExpansion;

  /// No description provided for @auditReasonInitialSetup.
  ///
  /// In en, this message translates to:
  /// **'Initial setup'**
  String get auditReasonInitialSetup;

  /// No description provided for @auditReasonInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid code'**
  String get auditReasonInvalidCode;

  /// No description provided for @auditReasonInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Invalid credentials'**
  String get auditReasonInvalidCredentials;

  /// No description provided for @auditReasonLegal.
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get auditReasonLegal;

  /// No description provided for @auditReasonLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get auditReasonLocked;

  /// No description provided for @auditReasonManualCorrection.
  ///
  /// In en, this message translates to:
  /// **'Manual correction'**
  String get auditReasonManualCorrection;

  /// No description provided for @auditReasonOnboarding.
  ///
  /// In en, this message translates to:
  /// **'Onboarding'**
  String get auditReasonOnboarding;

  /// No description provided for @auditReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get auditReasonOther;

  /// No description provided for @auditReasonPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get auditReasonPrivacy;

  /// No description provided for @auditReasonPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get auditReasonPublish;

  /// No description provided for @auditReasonRotatedTokenReused.
  ///
  /// In en, this message translates to:
  /// **'Rotated token reused'**
  String get auditReasonRotatedTokenReused;

  /// No description provided for @auditReasonSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get auditReasonSecurity;

  /// No description provided for @auditSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get auditSort;

  /// Source JSON key "auditTotalEvents" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} events'**
  String auditTotalEvents(String count);

  /// No description provided for @badgeSafetyCritical.
  ///
  /// In en, this message translates to:
  /// **'Safety critical'**
  String get badgeSafetyCritical;

  /// No description provided for @buttonAuditExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get buttonAuditExportCsv;

  /// No description provided for @buttonAuditExportJson.
  ///
  /// In en, this message translates to:
  /// **'Export JSON'**
  String get buttonAuditExportJson;

  /// No description provided for @buttonAuditViewAll.
  ///
  /// In en, this message translates to:
  /// **'View audit log'**
  String get buttonAuditViewAll;

  /// No description provided for @buttonCategoryAdd.
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get buttonCategoryAdd;

  /// No description provided for @buttonClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get buttonClearFilters;

  /// No description provided for @buttonContentActivate.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get buttonContentActivate;

  /// No description provided for @buttonDocumentTypeAdd.
  ///
  /// In en, this message translates to:
  /// **'Add document type'**
  String get buttonDocumentTypeAdd;

  /// No description provided for @buttonHealthReview.
  ///
  /// In en, this message translates to:
  /// **'Review health'**
  String get buttonHealthReview;

  /// No description provided for @buttonItemAdd.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get buttonItemAdd;

  /// No description provided for @buttonItemCreateDraft.
  ///
  /// In en, this message translates to:
  /// **'Save as draft'**
  String get buttonItemCreateDraft;

  /// No description provided for @buttonItemCreatePublish.
  ///
  /// In en, this message translates to:
  /// **'Create & publish'**
  String get buttonItemCreatePublish;

  /// No description provided for @buttonItemPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish item'**
  String get buttonItemPublish;

  /// No description provided for @buttonItemRetire.
  ///
  /// In en, this message translates to:
  /// **'Retire item'**
  String get buttonItemRetire;

  /// No description provided for @buttonItemSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get buttonItemSaveDraft;

  /// No description provided for @buttonLanguageAdd.
  ///
  /// In en, this message translates to:
  /// **'Add language'**
  String get buttonLanguageAdd;

  /// No description provided for @buttonLanguageCancelGeneration.
  ///
  /// In en, this message translates to:
  /// **'Cancel generation'**
  String get buttonLanguageCancelGeneration;

  /// No description provided for @buttonLanguageCompleteTranslations.
  ///
  /// In en, this message translates to:
  /// **'Complete translations'**
  String get buttonLanguageCompleteTranslations;

  /// No description provided for @buttonLanguageGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate translations'**
  String get buttonLanguageGenerate;

  /// No description provided for @buttonLanguagePublish.
  ///
  /// In en, this message translates to:
  /// **'Publish language'**
  String get buttonLanguagePublish;

  /// No description provided for @buttonLanguageRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry failed keys'**
  String get buttonLanguageRetryFailed;

  /// No description provided for @buttonLanguageReview.
  ///
  /// In en, this message translates to:
  /// **'Review translations'**
  String get buttonLanguageReview;

  /// No description provided for @buttonMeasureBandAdd.
  ///
  /// In en, this message translates to:
  /// **'Add band'**
  String get buttonMeasureBandAdd;

  /// No description provided for @buttonMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get buttonMoreOptions;

  /// No description provided for @buttonOpenLanguageWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Open language workspace'**
  String get buttonOpenLanguageWorkspace;

  /// No description provided for @buttonOptionSetAdd.
  ///
  /// In en, this message translates to:
  /// **'Add option set'**
  String get buttonOptionSetAdd;

  /// No description provided for @buttonOptionValueAdd.
  ///
  /// In en, this message translates to:
  /// **'Add value'**
  String get buttonOptionValueAdd;

  /// No description provided for @buttonOptionValueEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit value'**
  String get buttonOptionValueEdit;

  /// No description provided for @buttonPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get buttonPublish;

  /// No description provided for @buttonQueueApproveSelected.
  ///
  /// In en, this message translates to:
  /// **'Approve selected'**
  String get buttonQueueApproveSelected;

  /// No description provided for @buttonQueueExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get buttonQueueExport;

  /// No description provided for @buttonQueuePublishLanguage.
  ///
  /// In en, this message translates to:
  /// **'Publish language'**
  String get buttonQueuePublishLanguage;

  /// No description provided for @buttonReleaseApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve release'**
  String get buttonReleaseApprove;

  /// No description provided for @buttonReleaseCreate.
  ///
  /// In en, this message translates to:
  /// **'Create release'**
  String get buttonReleaseCreate;

  /// No description provided for @buttonReleaseDeprecate.
  ///
  /// In en, this message translates to:
  /// **'Deprecate release'**
  String get buttonReleaseDeprecate;

  /// No description provided for @buttonReleasePublish.
  ///
  /// In en, this message translates to:
  /// **'Publish release'**
  String get buttonReleasePublish;

  /// No description provided for @buttonReleaseSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit for review'**
  String get buttonReleaseSubmit;

  /// No description provided for @buttonRetire.
  ///
  /// In en, this message translates to:
  /// **'Retire'**
  String get buttonRetire;

  /// No description provided for @buttonSeedLoadDefault.
  ///
  /// In en, this message translates to:
  /// **'Load default checklist'**
  String get buttonSeedLoadDefault;

  /// No description provided for @buttonTemplateAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get buttonTemplateAddItem;

  /// No description provided for @buttonTemplateApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get buttonTemplateApprove;

  /// No description provided for @buttonTemplateDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get buttonTemplateDuplicate;

  /// No description provided for @buttonTemplatePublish.
  ///
  /// In en, this message translates to:
  /// **'Publish template'**
  String get buttonTemplatePublish;

  /// No description provided for @buttonTemplateReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get buttonTemplateReject;

  /// No description provided for @buttonTemplateView.
  ///
  /// In en, this message translates to:
  /// **'View template'**
  String get buttonTemplateView;

  /// No description provided for @buttonTemplatesView.
  ///
  /// In en, this message translates to:
  /// **'View templates'**
  String get buttonTemplatesView;

  /// No description provided for @buttonUiMessagesReviewApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve review'**
  String get buttonUiMessagesReviewApprove;

  /// No description provided for @buttonUiMessagesReviewDownload.
  ///
  /// In en, this message translates to:
  /// **'Download JSON'**
  String get buttonUiMessagesReviewDownload;

  /// No description provided for @buttonUiMessagesReviewSave.
  ///
  /// In en, this message translates to:
  /// **'Save review'**
  String get buttonUiMessagesReviewSave;

  /// No description provided for @buttonViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get buttonViewAll;

  /// No description provided for @buttonViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get buttonViewDetails;

  /// No description provided for @buttonWorkshopAddStaff.
  ///
  /// In en, this message translates to:
  /// **'Add workshop administrator'**
  String get buttonWorkshopAddStaff;

  /// No description provided for @buttonWorkshopDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate workshop'**
  String get buttonWorkshopDeactivate;

  /// No description provided for @buttonWorkshopReactivate.
  ///
  /// In en, this message translates to:
  /// **'Reactivate workshop'**
  String get buttonWorkshopReactivate;

  /// No description provided for @buttonWorkshopResetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get buttonWorkshopResetPassword;

  /// No description provided for @chartJobsByStatus.
  ///
  /// In en, this message translates to:
  /// **'Jobs by status'**
  String get chartJobsByStatus;

  /// No description provided for @chartReportsByMonth.
  ///
  /// In en, this message translates to:
  /// **'Reports by month'**
  String get chartReportsByMonth;

  /// No description provided for @checklistBuilderButtonAddItems.
  ///
  /// In en, this message translates to:
  /// **'Add items'**
  String get checklistBuilderButtonAddItems;

  /// No description provided for @checklistBuilderButtonRemoveItem.
  ///
  /// In en, this message translates to:
  /// **'Remove item'**
  String get checklistBuilderButtonRemoveItem;

  /// No description provided for @checklistBuilderEmptyCategoryItems.
  ///
  /// In en, this message translates to:
  /// **'No items added to this category yet.'**
  String get checklistBuilderEmptyCategoryItems;

  /// No description provided for @checklistBuilderItemPickerDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Add items to category'**
  String get checklistBuilderItemPickerDialogTitle;

  /// No description provided for @checklistBuilderNoCategorySelected.
  ///
  /// In en, this message translates to:
  /// **'Select a category to view and order its items'**
  String get checklistBuilderNoCategorySelected;

  /// No description provided for @checklistBuilderPublishBlockedDesc.
  ///
  /// In en, this message translates to:
  /// **'Resolve the issues below before publishing this template version.'**
  String get checklistBuilderPublishBlockedDesc;

  /// No description provided for @checklistBuilderPublishBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Publish blocked'**
  String get checklistBuilderPublishBlockedTitle;

  /// No description provided for @checklistBuilderReadyToPublishDesc.
  ///
  /// In en, this message translates to:
  /// **'All categories and items are configured and ready for live workshop use.'**
  String get checklistBuilderReadyToPublishDesc;

  /// No description provided for @checklistBuilderSearchItems.
  ///
  /// In en, this message translates to:
  /// **'Search items by code or label...'**
  String get checklistBuilderSearchItems;

  /// No description provided for @checklistBuilderSelectedCategory.
  ///
  /// In en, this message translates to:
  /// **'Selected category'**
  String get checklistBuilderSelectedCategory;

  /// No description provided for @checklistCatalogSnapshotExplanation.
  ///
  /// In en, this message translates to:
  /// **'Categories group items and option sets. Workshop Admin builds inspection templates from them.'**
  String get checklistCatalogSnapshotExplanation;

  /// No description provided for @checklistCategoriesButtonViewItems.
  ///
  /// In en, this message translates to:
  /// **'View items'**
  String get checklistCategoriesButtonViewItems;

  /// Source JSON key "checklistCategoriesCountMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} categories'**
  String checklistCategoriesCountMany(String count);

  /// Source JSON key "checklistCategoriesCountOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} category'**
  String checklistCategoriesCountOne(String count);

  /// No description provided for @checklistCategoriesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Categories organize inspection checkpoints into logical vehicle systems.'**
  String get checklistCategoriesEmptyBody;

  /// No description provided for @checklistCategoriesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No categories yet'**
  String get checklistCategoriesEmptyTitle;

  /// Source JSON key "checklist.categories.itemCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String checklistCategoriesItemCount(String count);

  /// Source JSON key "checklist.categories.order" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Order #{order}'**
  String checklistCategoriesOrder(String order);

  /// No description provided for @checklistColCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get checklistColCategory;

  /// No description provided for @checklistColItem.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get checklistColItem;

  /// No description provided for @checklistColSafety.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get checklistColSafety;

  /// No description provided for @checklistColUnitTool.
  ///
  /// In en, this message translates to:
  /// **'Unit / tool'**
  String get checklistColUnitTool;

  /// No description provided for @checklistColVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get checklistColVersion;

  /// Source JSON key "checklistDraftMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} drafts'**
  String checklistDraftMany(String count);

  /// Source JSON key "checklistDraftOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} draft'**
  String checklistDraftOne(String count);

  /// No description provided for @checklistEditorButtonCreateDraftToEdit.
  ///
  /// In en, this message translates to:
  /// **'Create draft to edit'**
  String get checklistEditorButtonCreateDraftToEdit;

  /// No description provided for @checklistEditorEvidenceResult.
  ///
  /// In en, this message translates to:
  /// **'Result'**
  String get checklistEditorEvidenceResult;

  /// No description provided for @checklistEditorPublishedBannerBody.
  ///
  /// In en, this message translates to:
  /// **'This item is published. Create a draft version to make changes.'**
  String get checklistEditorPublishedBannerBody;

  /// No description provided for @checklistEditorPublishedBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Published version is locked'**
  String get checklistEditorPublishedBannerTitle;

  /// No description provided for @checklistEditorStepRailTitle.
  ///
  /// In en, this message translates to:
  /// **'Configuration steps'**
  String get checklistEditorStepRailTitle;

  /// No description provided for @checklistEditorSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Item summary'**
  String get checklistEditorSummaryTitle;

  /// Source JSON key "checklist.health.affectedCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} affected'**
  String checklistHealthAffectedCount(String count);

  /// No description provided for @checklistHealthAllHealthyBody.
  ///
  /// In en, this message translates to:
  /// **'Every checklist item, category, option set, and template passed system integrity rules.'**
  String get checklistHealthAllHealthyBody;

  /// No description provided for @checklistHealthAllHealthyTitle.
  ///
  /// In en, this message translates to:
  /// **'All checklist configurations healthy'**
  String get checklistHealthAllHealthyTitle;

  /// No description provided for @checklistHealthCheckGeneric.
  ///
  /// In en, this message translates to:
  /// **'Configuration check'**
  String get checklistHealthCheckGeneric;

  /// No description provided for @checklistHealthCheckMeasurementBands.
  ///
  /// In en, this message translates to:
  /// **'Measurement band continuity'**
  String get checklistHealthCheckMeasurementBands;

  /// No description provided for @checklistHealthCheckNumericMeasurements.
  ///
  /// In en, this message translates to:
  /// **'Numeric measurement configuration'**
  String get checklistHealthCheckNumericMeasurements;

  /// No description provided for @checklistHealthCheckRetiredOptions.
  ///
  /// In en, this message translates to:
  /// **'Retired option references'**
  String get checklistHealthCheckRetiredOptions;

  /// No description provided for @checklistHealthCheckSafetyEvidence.
  ///
  /// In en, this message translates to:
  /// **'Safety-critical evidence rules'**
  String get checklistHealthCheckSafetyEvidence;

  /// No description provided for @checklistHealthCheckTemplateItems.
  ///
  /// In en, this message translates to:
  /// **'Template item population'**
  String get checklistHealthCheckTemplateItems;

  /// No description provided for @checklistHealthCheckTranslations.
  ///
  /// In en, this message translates to:
  /// **'Translation completeness'**
  String get checklistHealthCheckTranslations;

  /// No description provided for @checklistHealthIssueFound.
  ///
  /// In en, this message translates to:
  /// **'Issue found'**
  String get checklistHealthIssueFound;

  /// No description provided for @checklistHealthIssuesFound.
  ///
  /// In en, this message translates to:
  /// **'Issues found'**
  String get checklistHealthIssuesFound;

  /// Source JSON key "checklistHealthIssuesMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} issues'**
  String checklistHealthIssuesMany(String count);

  /// Source JSON key "checklistHealthIssuesOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} issue'**
  String checklistHealthIssuesOne(String count);

  /// No description provided for @checklistHealthSeverityBadgeError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get checklistHealthSeverityBadgeError;

  /// No description provided for @checklistHealthSeverityBadgeHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get checklistHealthSeverityBadgeHealthy;

  /// No description provided for @checklistHealthSeverityBadgeWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get checklistHealthSeverityBadgeWarning;

  /// No description provided for @checklistHealthSeverityErrors.
  ///
  /// In en, this message translates to:
  /// **'Errors'**
  String get checklistHealthSeverityErrors;

  /// No description provided for @checklistHealthSeverityHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get checklistHealthSeverityHealthy;

  /// No description provided for @checklistHealthSeverityWarnings.
  ///
  /// In en, this message translates to:
  /// **'Warnings'**
  String get checklistHealthSeverityWarnings;

  /// No description provided for @checklistHealthTotalChecks.
  ///
  /// In en, this message translates to:
  /// **'Total checks'**
  String get checklistHealthTotalChecks;

  /// Source JSON key "checklist.issuesCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} issues'**
  String checklistIssuesCount(String count);

  /// No description provided for @checklistItemsButtonCreateFirst.
  ///
  /// In en, this message translates to:
  /// **'Create first item'**
  String get checklistItemsButtonCreateFirst;

  /// Source JSON key "checklistItemsCountMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String checklistItemsCountMany(String count);

  /// Source JSON key "checklistItemsCountOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} item'**
  String checklistItemsCountOne(String count);

  /// No description provided for @checklistItemsEmptyFilteredBody.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search terms, category, or status filter.'**
  String get checklistItemsEmptyFilteredBody;

  /// No description provided for @checklistItemsEmptyFilteredTitle.
  ///
  /// In en, this message translates to:
  /// **'No items match these filters'**
  String get checklistItemsEmptyFilteredTitle;

  /// No description provided for @checklistItemsEmptyInitialBody.
  ///
  /// In en, this message translates to:
  /// **'Checklist items define individual vehicle inspection points.'**
  String get checklistItemsEmptyInitialBody;

  /// No description provided for @checklistItemsEmptyInitialTitle.
  ///
  /// In en, this message translates to:
  /// **'No checklist items yet'**
  String get checklistItemsEmptyInitialTitle;

  /// No description provided for @checklistOptionSetsButtonAddValue.
  ///
  /// In en, this message translates to:
  /// **'Add value'**
  String get checklistOptionSetsButtonAddValue;

  /// No description provided for @checklistOptionSetsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Option sets provide standardized selection choices for inspection items.'**
  String get checklistOptionSetsEmptyBody;

  /// No description provided for @checklistOptionSetsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No option sets yet'**
  String get checklistOptionSetsEmptyTitle;

  /// No description provided for @checklistOptionSetsEmptyValues.
  ///
  /// In en, this message translates to:
  /// **'No option values configured yet.'**
  String get checklistOptionSetsEmptyValues;

  /// Source JSON key "checklist.optionSets.valueCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} values'**
  String checklistOptionSetsValueCount(String count);

  /// Source JSON key "checklistPublishedMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} published'**
  String checklistPublishedMany(String count);

  /// Source JSON key "checklistPublishedOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} published'**
  String checklistPublishedOne(String count);

  /// No description provided for @checklistStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get checklistStatusActive;

  /// No description provided for @checklistStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get checklistStatusDraft;

  /// No description provided for @checklistStatusPublished.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get checklistStatusPublished;

  /// No description provided for @checklistStatusRetired.
  ///
  /// In en, this message translates to:
  /// **'Retired'**
  String get checklistStatusRetired;

  /// No description provided for @checklistStatusReview.
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get checklistStatusReview;

  /// Source JSON key "checklist.tabWithCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{label} ({count})'**
  String checklistTabWithCount(String label, String count);

  /// No description provided for @checklistTemplatesButtonOpenBuilder.
  ///
  /// In en, this message translates to:
  /// **'Open builder'**
  String get checklistTemplatesButtonOpenBuilder;

  /// No description provided for @checklistTemplatesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Inspection templates group and order categories and items for workshop jobs.'**
  String get checklistTemplatesEmptyBody;

  /// No description provided for @checklistTemplatesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No templates yet'**
  String get checklistTemplatesEmptyTitle;

  /// No description provided for @checklistTemplatesReadinessBlocked.
  ///
  /// In en, this message translates to:
  /// **'Publish blocked'**
  String get checklistTemplatesReadinessBlocked;

  /// No description provided for @checklistTemplatesReadinessNeedsCategories.
  ///
  /// In en, this message translates to:
  /// **'Needs categories'**
  String get checklistTemplatesReadinessNeedsCategories;

  /// No description provided for @checklistTemplatesReadinessNeedsItems.
  ///
  /// In en, this message translates to:
  /// **'Needs items'**
  String get checklistTemplatesReadinessNeedsItems;

  /// No description provided for @checklistTemplatesReadinessReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to publish'**
  String get checklistTemplatesReadinessReady;

  /// Source JSON key "checklist.templates.structure" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{categories} categories · {items} items'**
  String checklistTemplatesStructure(String categories, String items);

  /// Source JSON key "checklist.templates.version" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String checklistTemplatesVersion(String version);

  /// No description provided for @dashActiveJobs.
  ///
  /// In en, this message translates to:
  /// **'Active jobs'**
  String get dashActiveJobs;

  /// No description provided for @dashActiveJobsCaption.
  ///
  /// In en, this message translates to:
  /// **'Jobs in draft, scheduled, assigned or in progress'**
  String get dashActiveJobsCaption;

  /// Source JSON key "dashActiveOfTotal" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{active} of {total} active'**
  String dashActiveOfTotal(String active, String total);

  /// No description provided for @dashActiveWorkshops.
  ///
  /// In en, this message translates to:
  /// **'Active workshops'**
  String get dashActiveWorkshops;

  /// No description provided for @dashActiveWorkshopsCaption.
  ///
  /// In en, this message translates to:
  /// **'Workshop organisations currently active'**
  String get dashActiveWorkshopsCaption;

  /// No description provided for @dashActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get dashActivity;

  /// No description provided for @dashAdmins.
  ///
  /// In en, this message translates to:
  /// **'Admins'**
  String get dashAdmins;

  /// No description provided for @dashAvgScore.
  ///
  /// In en, this message translates to:
  /// **'Avg score'**
  String get dashAvgScore;

  /// No description provided for @dashChecklistHealth.
  ///
  /// In en, this message translates to:
  /// **'Namespaces missing EN/AR content'**
  String get dashChecklistHealth;

  /// No description provided for @dashChecklistHealthCaption.
  ///
  /// In en, this message translates to:
  /// **'Namespaces missing English/Arabic translations'**
  String get dashChecklistHealthCaption;

  /// No description provided for @dashChecklistIssues.
  ///
  /// In en, this message translates to:
  /// **'Checklist issues'**
  String get dashChecklistIssues;

  /// No description provided for @dashConfig.
  ///
  /// In en, this message translates to:
  /// **'Configuration'**
  String get dashConfig;

  /// No description provided for @dashControlRoom.
  ///
  /// In en, this message translates to:
  /// **'Control Room'**
  String get dashControlRoom;

  /// No description provided for @dashCreatedInRange.
  ///
  /// In en, this message translates to:
  /// **'Created in range'**
  String get dashCreatedInRange;

  /// Source JSON key "dashDaysAgo" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} days ago'**
  String dashDaysAgo(String count);

  /// No description provided for @dashFlow.
  ///
  /// In en, this message translates to:
  /// **'Flow'**
  String get dashFlow;

  /// Source JSON key "dashHoursAgo" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} hr ago'**
  String dashHoursAgo(String count);

  /// No description provided for @dashJobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get dashJobs;

  /// Source JSON key "dashJobsInRange" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} jobs in range'**
  String dashJobsInRange(String count);

  /// No description provided for @dashJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get dashJustNow;

  /// No description provided for @dashLanguagesLive.
  ///
  /// In en, this message translates to:
  /// **'Languages live'**
  String get dashLanguagesLive;

  /// No description provided for @dashLanguagesLiveCaption.
  ///
  /// In en, this message translates to:
  /// **'Languages published and live'**
  String get dashLanguagesLiveCaption;

  /// Source JSON key "dashLiveOfTotal" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{live} live of {total}'**
  String dashLiveOfTotal(String live, String total);

  /// Source JSON key "dashMinutesAgo" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String dashMinutesAgo(String count);

  /// No description provided for @dashNoData.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get dashNoData;

  /// No description provided for @dashOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get dashOther;

  /// No description provided for @dashPendingReviews.
  ///
  /// In en, this message translates to:
  /// **'Pending reviews'**
  String get dashPendingReviews;

  /// No description provided for @dashPendingReviewsCaption.
  ///
  /// In en, this message translates to:
  /// **'Reports waiting for approval'**
  String get dashPendingReviewsCaption;

  /// No description provided for @dashPublishedReports.
  ///
  /// In en, this message translates to:
  /// **'Published reports'**
  String get dashPublishedReports;

  /// No description provided for @dashPublishedReportsCaption.
  ///
  /// In en, this message translates to:
  /// **'Reports with an active public link'**
  String get dashPublishedReportsCaption;

  /// No description provided for @dashQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get dashQuality;

  /// No description provided for @dashRange14d.
  ///
  /// In en, this message translates to:
  /// **'14D'**
  String get dashRange14d;

  /// No description provided for @dashRange30d.
  ///
  /// In en, this message translates to:
  /// **'30D'**
  String get dashRange30d;

  /// No description provided for @dashRange7d.
  ///
  /// In en, this message translates to:
  /// **'7D'**
  String get dashRange7d;

  /// Source JSON key "dashReadyOfTotal" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{ready} of {total} ready'**
  String dashReadyOfTotal(String ready, String total);

  /// No description provided for @dashReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get dashReports;

  /// Source JSON key "dashScoredSummary" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{scored} scored · {capped} safety-capped'**
  String dashScoredSummary(String scored, String capped);

  /// No description provided for @dashStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get dashStaff;

  /// No description provided for @dashTechnicians.
  ///
  /// In en, this message translates to:
  /// **'Technicians'**
  String get dashTechnicians;

  /// No description provided for @dashTechniciansCaption.
  ///
  /// In en, this message translates to:
  /// **'Active technician accounts'**
  String get dashTechniciansCaption;

  /// Source JSON key "dashTemplateUsage" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{jobs} jobs · {published} published'**
  String dashTemplateUsage(String jobs, String published);

  /// No description provided for @dashTemplates.
  ///
  /// In en, this message translates to:
  /// **'Top templates'**
  String get dashTemplates;

  /// Source JSON key "dashTotalCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} total'**
  String dashTotalCount(String count);

  /// No description provided for @dashTurnaround.
  ///
  /// In en, this message translates to:
  /// **'Turnaround'**
  String get dashTurnaround;

  /// Source JSON key "dashUpdated" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String dashUpdated(String time);

  /// No description provided for @dashWatchlist.
  ///
  /// In en, this message translates to:
  /// **'Watchlist'**
  String get dashWatchlist;

  /// No description provided for @dashWorkshops.
  ///
  /// In en, this message translates to:
  /// **'Workshops'**
  String get dashWorkshops;

  /// No description provided for @dashboardActionCenterAllLive.
  ///
  /// In en, this message translates to:
  /// **'All supported languages are live and published.'**
  String get dashboardActionCenterAllLive;

  /// No description provided for @dashboardActionCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Language setup action center'**
  String get dashboardActionCenterTitle;

  /// No description provided for @dashboardAlertChecklistAction.
  ///
  /// In en, this message translates to:
  /// **'Review checklist health'**
  String get dashboardAlertChecklistAction;

  /// No description provided for @dashboardAlertChecklistBody.
  ///
  /// In en, this message translates to:
  /// **'Some namespaces are missing English or Arabic content. Review the checklist health console for details; configuration health checks are reported separately.'**
  String get dashboardAlertChecklistBody;

  /// No description provided for @dashboardAlertChecklistTitle.
  ///
  /// In en, this message translates to:
  /// **'Namespaces missing EN/AR content'**
  String get dashboardAlertChecklistTitle;

  /// No description provided for @dashboardAlertLanguagesAction.
  ///
  /// In en, this message translates to:
  /// **'Open languages'**
  String get dashboardAlertLanguagesAction;

  /// Source JSON key "dashboard.alert.languages.body" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Incomplete translations for: {languages}.'**
  String dashboardAlertLanguagesBody(String languages);

  /// No description provided for @dashboardAlertLanguagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Languages waiting for translation'**
  String get dashboardAlertLanguagesTitle;

  /// No description provided for @dashboardAlertReportsFailedAction.
  ///
  /// In en, this message translates to:
  /// **'Open reports'**
  String get dashboardAlertReportsFailedAction;

  /// Source JSON key "dashboard.alert.reportsFailed.body" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} report document(s) failed to generate and need retry.'**
  String dashboardAlertReportsFailedBody(String count);

  /// No description provided for @dashboardAlertReportsFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Report generation failures'**
  String get dashboardAlertReportsFailedTitle;

  /// No description provided for @dashboardAlertReportsUnpublishedAction.
  ///
  /// In en, this message translates to:
  /// **'Open reports'**
  String get dashboardAlertReportsUnpublishedAction;

  /// Source JSON key "dashboard.alert.reportsUnpublished.body" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} published job(s) have no active public link.'**
  String dashboardAlertReportsUnpublishedBody(String count);

  /// No description provided for @dashboardAlertReportsUnpublishedTitle.
  ///
  /// In en, this message translates to:
  /// **'Unpublished reports'**
  String get dashboardAlertReportsUnpublishedTitle;

  /// No description provided for @dashboardConfigCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get dashboardConfigCategories;

  /// No description provided for @dashboardConfigItems.
  ///
  /// In en, this message translates to:
  /// **'Published items'**
  String get dashboardConfigItems;

  /// No description provided for @dashboardConfigTemplates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get dashboardConfigTemplates;

  /// No description provided for @dashboardConfigTitle.
  ///
  /// In en, this message translates to:
  /// **'Configuration'**
  String get dashboardConfigTitle;

  /// No description provided for @dashboardConfigVersions.
  ///
  /// In en, this message translates to:
  /// **'Published versions'**
  String get dashboardConfigVersions;

  /// Source JSON key "dashboard.days" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String dashboardDays(String count);

  /// No description provided for @dashboardFlowCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get dashboardFlowCreated;

  /// No description provided for @dashboardFlowEmpty.
  ///
  /// In en, this message translates to:
  /// **'No job activity in this range'**
  String get dashboardFlowEmpty;

  /// No description provided for @dashboardFlowPublished.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get dashboardFlowPublished;

  /// No description provided for @dashboardFlowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Jobs created and published per day'**
  String get dashboardFlowSubtitle;

  /// No description provided for @dashboardFlowTitle.
  ///
  /// In en, this message translates to:
  /// **'Job flow'**
  String get dashboardFlowTitle;

  /// Source JSON key "dashboard.healthSummary.multiple" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} configuration issues'**
  String dashboardHealthSummaryMultiple(String count);

  /// No description provided for @dashboardHealthSummarySingle.
  ///
  /// In en, this message translates to:
  /// **'1 checklist configuration issue'**
  String get dashboardHealthSummarySingle;

  /// No description provided for @dashboardInsightsError.
  ///
  /// In en, this message translates to:
  /// **'Could not load dashboard insights.'**
  String get dashboardInsightsError;

  /// No description provided for @dashboardInsightsRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get dashboardInsightsRetry;

  /// Source JSON key "dashboard.kpi.checklist.issuesCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} issues'**
  String dashboardKpiChecklistIssuesCount(String count);

  /// Source JSON key "dashboard.kpi.jobs.activeCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String dashboardKpiJobsActiveCount(String count);

  /// Source JSON key "dashboard.kpi.languages.inSetup" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} in setup'**
  String dashboardKpiLanguagesInSetup(String count);

  /// Source JSON key "dashboard.kpi.languages.liveCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} live'**
  String dashboardKpiLanguagesLiveCount(String count);

  /// Source JSON key "dashboard.kpi.languages.liveWithSetup" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{liveCount} live · {setupCount} in setup'**
  String dashboardKpiLanguagesLiveWithSetup(String liveCount, String setupCount);

  /// Source JSON key "dashboard.kpi.reports.publishedCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} reports'**
  String dashboardKpiReportsPublishedCount(String count);

  /// Source JSON key "dashboard.kpi.reviews.pendingCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} pending'**
  String dashboardKpiReviewsPendingCount(String count);

  /// No description provided for @dashboardLanguagesDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get dashboardLanguagesDraft;

  /// No description provided for @dashboardLanguagesLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get dashboardLanguagesLive;

  /// No description provided for @dashboardLanguagesReview.
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get dashboardLanguagesReview;

  /// No description provided for @dashboardLanguagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Languages'**
  String get dashboardLanguagesTitle;

  /// No description provided for @dashboardLanguagesTranslating.
  ///
  /// In en, this message translates to:
  /// **'Translating'**
  String get dashboardLanguagesTranslating;

  /// Source JSON key "dashboard.needsAttention.checklistIssues" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Checklist health issues detected ({count})'**
  String dashboardNeedsAttentionChecklistIssues(String count);

  /// No description provided for @dashboardNeedsAttentionEmpty.
  ///
  /// In en, this message translates to:
  /// **'No items need attention — operations and configurations are clear.'**
  String get dashboardNeedsAttentionEmpty;

  /// Source JSON key "dashboard.needsAttention.languageInSetup" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{language} setup incomplete ({status})'**
  String dashboardNeedsAttentionLanguageInSetup(String language, String status);

  /// Source JSON key "dashboard.needsAttention.pendingReviews" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Reports awaiting approval ({count})'**
  String dashboardNeedsAttentionPendingReviews(String count);

  /// No description provided for @dashboardNeedsAttentionTitle.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get dashboardNeedsAttentionTitle;

  /// No description provided for @dashboardQuickActionsAddChecklistItem.
  ///
  /// In en, this message translates to:
  /// **'Add checklist item'**
  String get dashboardQuickActionsAddChecklistItem;

  /// No description provided for @dashboardQuickActionsAddChecklistItemDesc.
  ///
  /// In en, this message translates to:
  /// **'Create an inspection point in master library'**
  String get dashboardQuickActionsAddChecklistItemDesc;

  /// No description provided for @dashboardQuickActionsAddLanguage.
  ///
  /// In en, this message translates to:
  /// **'Add language'**
  String get dashboardQuickActionsAddLanguage;

  /// No description provided for @dashboardQuickActionsAddLanguageDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable a new localized language'**
  String get dashboardQuickActionsAddLanguageDesc;

  /// No description provided for @dashboardQuickActionsAddWorkshop.
  ///
  /// In en, this message translates to:
  /// **'Add workshop'**
  String get dashboardQuickActionsAddWorkshop;

  /// No description provided for @dashboardQuickActionsAddWorkshopDesc.
  ///
  /// In en, this message translates to:
  /// **'Register a new workshop organization'**
  String get dashboardQuickActionsAddWorkshopDesc;

  /// No description provided for @dashboardQuickActionsCreateTemplate.
  ///
  /// In en, this message translates to:
  /// **'Create template'**
  String get dashboardQuickActionsCreateTemplate;

  /// No description provided for @dashboardQuickActionsCreateTemplateDesc.
  ///
  /// In en, this message translates to:
  /// **'Assemble inspection checklist template'**
  String get dashboardQuickActionsCreateTemplateDesc;

  /// No description provided for @dashboardQuickActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get dashboardQuickActionsTitle;

  /// No description provided for @dashboardQuickActionsViewHealth.
  ///
  /// In en, this message translates to:
  /// **'View checklist health'**
  String get dashboardQuickActionsViewHealth;

  /// No description provided for @dashboardQuickActionsViewHealthDesc.
  ///
  /// In en, this message translates to:
  /// **'Audit consistency, translations, and templates'**
  String get dashboardQuickActionsViewHealthDesc;

  /// No description provided for @dashboardReportsActiveLinks.
  ///
  /// In en, this message translates to:
  /// **'Active links'**
  String get dashboardReportsActiveLinks;

  /// No description provided for @dashboardReportsDocumentsFailed.
  ///
  /// In en, this message translates to:
  /// **'Documents failed'**
  String get dashboardReportsDocumentsFailed;

  /// No description provided for @dashboardReportsDocumentsReady.
  ///
  /// In en, this message translates to:
  /// **'Documents ready'**
  String get dashboardReportsDocumentsReady;

  /// No description provided for @dashboardReportsExports.
  ///
  /// In en, this message translates to:
  /// **'Exports'**
  String get dashboardReportsExports;

  /// No description provided for @dashboardReportsRevokedLinks.
  ///
  /// In en, this message translates to:
  /// **'Revoked links'**
  String get dashboardReportsRevokedLinks;

  /// No description provided for @dashboardReportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports & delivery'**
  String get dashboardReportsTitle;

  /// No description provided for @dashboardReportsVersions.
  ///
  /// In en, this message translates to:
  /// **'Report versions'**
  String get dashboardReportsVersions;

  /// No description provided for @dashboardSnapshotTitle.
  ///
  /// In en, this message translates to:
  /// **'Operations snapshot'**
  String get dashboardSnapshotTitle;

  /// No description provided for @dashboardStatusAttention.
  ///
  /// In en, this message translates to:
  /// **'Items need attention'**
  String get dashboardStatusAttention;

  /// Source JSON key "dashboard.status.attentionSubtitle" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} operational items need review or setup.'**
  String dashboardStatusAttentionSubtitle(String count);

  /// No description provided for @dashboardStatusHealthy.
  ///
  /// In en, this message translates to:
  /// **'All systems healthy'**
  String get dashboardStatusHealthy;

  /// No description provided for @dashboardStatusHealthySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Checklist configurations and operations are running normally.'**
  String get dashboardStatusHealthySubtitle;

  /// No description provided for @dashboardStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Jobs by status'**
  String get dashboardStatusTitle;

  /// No description provided for @dashboardWorkshopsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No workshop activity yet'**
  String get dashboardWorkshopsEmpty;

  /// Source JSON key "dashboard.workshops.jobs" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Jobs: {count}'**
  String dashboardWorkshopsJobs(String count);

  /// No description provided for @dashboardWorkshopsTitle.
  ///
  /// In en, this message translates to:
  /// **'Workshop leaders'**
  String get dashboardWorkshopsTitle;

  /// No description provided for @dialogCategoryEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get dialogCategoryEditTitle;

  /// No description provided for @dialogCategoryRetireTitle.
  ///
  /// In en, this message translates to:
  /// **'Retire category'**
  String get dialogCategoryRetireTitle;

  /// No description provided for @dialogImpactAffectedItems.
  ///
  /// In en, this message translates to:
  /// **'Affected items'**
  String get dialogImpactAffectedItems;

  /// No description provided for @dialogImpactAffectedJobs.
  ///
  /// In en, this message translates to:
  /// **'Affected jobs'**
  String get dialogImpactAffectedJobs;

  /// No description provided for @dialogImpactAffectedTemplates.
  ///
  /// In en, this message translates to:
  /// **'Affected templates'**
  String get dialogImpactAffectedTemplates;

  /// No description provided for @dialogImpactTitle.
  ///
  /// In en, this message translates to:
  /// **'Impact analysis'**
  String get dialogImpactTitle;

  /// No description provided for @dialogQueueEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit translation'**
  String get dialogQueueEditTitle;

  /// No description provided for @dialogRetireConfirm.
  ///
  /// In en, this message translates to:
  /// **'Retire this record? Referenced records cannot be deleted, only retired.'**
  String get dialogRetireConfirm;

  /// No description provided for @dialogSeedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Load the default checklist now? Existing records are kept and skipped.'**
  String get dialogSeedConfirm;

  /// No description provided for @dialogTemplateCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create template'**
  String get dialogTemplateCreateTitle;

  /// No description provided for @dialogWorkshopDeactivateConfirm.
  ///
  /// In en, this message translates to:
  /// **'Deactivate this workshop? Staff lose access until it is reactivated.'**
  String get dialogWorkshopDeactivateConfirm;

  /// No description provided for @documentsHintName.
  ///
  /// In en, this message translates to:
  /// **'e.g. Periodic Inspection Certificate'**
  String get documentsHintName;

  /// No description provided for @documentsHintTypeCode.
  ///
  /// In en, this message translates to:
  /// **'e.g. INSPECTION_REPORT'**
  String get documentsHintTypeCode;

  /// No description provided for @emptyActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'No recent activity recorded'**
  String get emptyActivityTitle;

  /// No description provided for @emptyAlertsBody.
  ///
  /// In en, this message translates to:
  /// **'No alerts — everything looks healthy.'**
  String get emptyAlertsBody;

  /// No description provided for @emptyDashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'No data yet — add your first workshop to get started.'**
  String get emptyDashboardTitle;

  /// No description provided for @emptyQueueBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing is missing for this language.'**
  String get emptyQueueBody;

  /// No description provided for @emptyQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'All translations complete'**
  String get emptyQueueTitle;

  /// No description provided for @emptyTemplateCategory.
  ///
  /// In en, this message translates to:
  /// **'No items in this category yet'**
  String get emptyTemplateCategory;

  /// No description provided for @emptyUiMessagesReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'No matching keys'**
  String get emptyUiMessagesReviewTitle;

  /// No description provided for @emptyWorkshopAdminsBody.
  ///
  /// In en, this message translates to:
  /// **'Add a workshop administrator to manage staff and templates.'**
  String get emptyWorkshopAdminsBody;

  /// No description provided for @emptyWorkshopAdminsTitle.
  ///
  /// In en, this message translates to:
  /// **'No workshop admins yet.'**
  String get emptyWorkshopAdminsTitle;

  /// No description provided for @emptyWorkshopPendingInvitationsBody.
  ///
  /// In en, this message translates to:
  /// **'Invitations appear here until the recipient signs in.'**
  String get emptyWorkshopPendingInvitationsBody;

  /// No description provided for @emptyWorkshopPendingInvitationsTitle.
  ///
  /// In en, this message translates to:
  /// **'No pending invitations.'**
  String get emptyWorkshopPendingInvitationsTitle;

  /// No description provided for @emptyWorkshopTechniciansBody.
  ///
  /// In en, this message translates to:
  /// **'Add technicians so this workshop can take inspection jobs.'**
  String get emptyWorkshopTechniciansBody;

  /// No description provided for @emptyWorkshopTechniciansTitle.
  ///
  /// In en, this message translates to:
  /// **'No technicians yet.'**
  String get emptyWorkshopTechniciansTitle;

  /// No description provided for @emptyWorkshopTemplatesBody.
  ///
  /// In en, this message translates to:
  /// **'Publish a global template before assigning it to workshops.'**
  String get emptyWorkshopTemplatesBody;

  /// No description provided for @emptyWorkshopTemplatesCreateFirst.
  ///
  /// In en, this message translates to:
  /// **'No published templates are available yet. Workshop Admin creates and publishes inspection templates.'**
  String get emptyWorkshopTemplatesCreateFirst;

  /// No description provided for @emptyWorkshopTemplatesTitle.
  ///
  /// In en, this message translates to:
  /// **'No published templates available'**
  String get emptyWorkshopTemplatesTitle;

  /// No description provided for @emptyWorkshopsBody.
  ///
  /// In en, this message translates to:
  /// **'Add your first workshop to start onboarding staff.'**
  String get emptyWorkshopsBody;

  /// No description provided for @emptyWorkshopsFilteredBody.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search terms or clearing your status filter.'**
  String get emptyWorkshopsFilteredBody;

  /// No description provided for @emptyWorkshopsFilteredTitle.
  ///
  /// In en, this message translates to:
  /// **'No workshops match these filters'**
  String get emptyWorkshopsFilteredTitle;

  /// No description provided for @emptyWorkshopsTitle.
  ///
  /// In en, this message translates to:
  /// **'No workshops yet'**
  String get emptyWorkshopsTitle;

  /// No description provided for @errorCategoryRetired.
  ///
  /// In en, this message translates to:
  /// **'That category is retired. Choose another.'**
  String get errorCategoryRetired;

  /// No description provided for @errorEmailExists.
  ///
  /// In en, this message translates to:
  /// **'That email already has an account.'**
  String get errorEmailExists;

  /// No description provided for @errorItemCodeExists.
  ///
  /// In en, this message translates to:
  /// **'That item code already exists. Choose another.'**
  String get errorItemCodeExists;

  /// No description provided for @errorLastPlatformAdmin.
  ///
  /// In en, this message translates to:
  /// **'The last platform admin cannot be disabled.'**
  String get errorLastPlatformAdmin;

  /// No description provided for @errorRoleNotPermitted.
  ///
  /// In en, this message translates to:
  /// **'Only workshop administrators can be added here.'**
  String get errorRoleNotPermitted;

  /// No description provided for @errorTranslationRequired.
  ///
  /// In en, this message translates to:
  /// **'Label and instruction are required.'**
  String get errorTranslationRequired;

  /// No description provided for @evidenceRulesInvalidDuration.
  ///
  /// In en, this message translates to:
  /// **'Durations must be positive seconds, and the minimum must be less than the maximum.'**
  String get evidenceRulesInvalidDuration;

  /// No description provided for @evidenceRulesSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Evidence rules could not be saved.'**
  String get evidenceRulesSaveFailed;

  /// No description provided for @fieldCategoryCode.
  ///
  /// In en, this message translates to:
  /// **'Category code'**
  String get fieldCategoryCode;

  /// No description provided for @fieldCategoryCodeHelper.
  ///
  /// In en, this message translates to:
  /// **'Generated from the name. Change it only if you need a specific code.'**
  String get fieldCategoryCodeHelper;

  /// No description provided for @fieldCategoryNameAr.
  ///
  /// In en, this message translates to:
  /// **'Category name (Arabic)'**
  String get fieldCategoryNameAr;

  /// No description provided for @fieldCategoryNameEn.
  ///
  /// In en, this message translates to:
  /// **'Category name (English)'**
  String get fieldCategoryNameEn;

  /// No description provided for @fieldCategoryOrder.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get fieldCategoryOrder;

  /// No description provided for @fieldCategorySelect.
  ///
  /// In en, this message translates to:
  /// **'Select a category'**
  String get fieldCategorySelect;

  /// No description provided for @fieldDocumentTypeCode.
  ///
  /// In en, this message translates to:
  /// **'Document type code'**
  String get fieldDocumentTypeCode;

  /// No description provided for @fieldEvidenceDurationHelper.
  ///
  /// In en, this message translates to:
  /// **'Optional, positive seconds. The minimum must be less than the maximum.'**
  String get fieldEvidenceDurationHelper;

  /// No description provided for @fieldEvidenceMaxDuration.
  ///
  /// In en, this message translates to:
  /// **'Maximum duration (seconds)'**
  String get fieldEvidenceMaxDuration;

  /// No description provided for @fieldEvidenceMinDuration.
  ///
  /// In en, this message translates to:
  /// **'Minimum duration (seconds)'**
  String get fieldEvidenceMinDuration;

  /// No description provided for @fieldEvidenceMinNotes.
  ///
  /// In en, this message translates to:
  /// **'Min note characters'**
  String get fieldEvidenceMinNotes;

  /// No description provided for @fieldEvidenceMinPhotos.
  ///
  /// In en, this message translates to:
  /// **'Min photos'**
  String get fieldEvidenceMinPhotos;

  /// No description provided for @fieldEvidenceMinVideos.
  ///
  /// In en, this message translates to:
  /// **'Min videos'**
  String get fieldEvidenceMinVideos;

  /// No description provided for @fieldEvidenceRequiredEvidenceType.
  ///
  /// In en, this message translates to:
  /// **'Required evidence type'**
  String get fieldEvidenceRequiredEvidenceType;

  /// No description provided for @fieldIssueAllowMultiple.
  ///
  /// In en, this message translates to:
  /// **'Allow multiple'**
  String get fieldIssueAllowMultiple;

  /// No description provided for @fieldIssueAllowedValues.
  ///
  /// In en, this message translates to:
  /// **'Allowed values'**
  String get fieldIssueAllowedValues;

  /// No description provided for @fieldIssueCode.
  ///
  /// In en, this message translates to:
  /// **'Field code'**
  String get fieldIssueCode;

  /// No description provided for @fieldIssueDecimalPlaces.
  ///
  /// In en, this message translates to:
  /// **'Decimal places'**
  String get fieldIssueDecimalPlaces;

  /// No description provided for @fieldIssueDependsOn.
  ///
  /// In en, this message translates to:
  /// **'Depends on'**
  String get fieldIssueDependsOn;

  /// No description provided for @fieldIssueDependsOnValue.
  ///
  /// In en, this message translates to:
  /// **'Depends on value'**
  String get fieldIssueDependsOnValue;

  /// No description provided for @fieldIssueInputType.
  ///
  /// In en, this message translates to:
  /// **'Input type'**
  String get fieldIssueInputType;

  /// No description provided for @fieldIssueOptionSet.
  ///
  /// In en, this message translates to:
  /// **'Option set'**
  String get fieldIssueOptionSet;

  /// No description provided for @fieldIssueRequiredForStatuses.
  ///
  /// In en, this message translates to:
  /// **'Required for statuses'**
  String get fieldIssueRequiredForStatuses;

  /// No description provided for @fieldItemAllowFreeText.
  ///
  /// In en, this message translates to:
  /// **'Allow free-text note'**
  String get fieldItemAllowFreeText;

  /// No description provided for @fieldItemCode.
  ///
  /// In en, this message translates to:
  /// **'Item code'**
  String get fieldItemCode;

  /// No description provided for @fieldItemCodeHelper.
  ///
  /// In en, this message translates to:
  /// **'Stable identifier used by templates and reports. Generated from the label.'**
  String get fieldItemCodeHelper;

  /// No description provided for @fieldItemInstructionAr.
  ///
  /// In en, this message translates to:
  /// **'Arabic instruction'**
  String get fieldItemInstructionAr;

  /// No description provided for @fieldItemInstructionEn.
  ///
  /// In en, this message translates to:
  /// **'English instruction'**
  String get fieldItemInstructionEn;

  /// No description provided for @fieldItemInstructionHelper.
  ///
  /// In en, this message translates to:
  /// **'What the technician should check, and how.'**
  String get fieldItemInstructionHelper;

  /// No description provided for @fieldItemLabelAr.
  ///
  /// In en, this message translates to:
  /// **'Label (Arabic)'**
  String get fieldItemLabelAr;

  /// No description provided for @fieldItemLabelEn.
  ///
  /// In en, this message translates to:
  /// **'Label (English)'**
  String get fieldItemLabelEn;

  /// No description provided for @fieldItemMaxTyreAge.
  ///
  /// In en, this message translates to:
  /// **'Max tyre age (years)'**
  String get fieldItemMaxTyreAge;

  /// No description provided for @fieldItemMeasurementUnit.
  ///
  /// In en, this message translates to:
  /// **'Measurement unit'**
  String get fieldItemMeasurementUnit;

  /// No description provided for @fieldItemMultiPoint.
  ///
  /// In en, this message translates to:
  /// **'Multi-point item'**
  String get fieldItemMultiPoint;

  /// No description provided for @fieldItemSensorHelper.
  ///
  /// In en, this message translates to:
  /// **'Tool or gauge the technician should use.'**
  String get fieldItemSensorHelper;

  /// No description provided for @fieldItemSensorTool.
  ///
  /// In en, this message translates to:
  /// **'Sensor / tool'**
  String get fieldItemSensorTool;

  /// No description provided for @fieldItemStandardSpecAr.
  ///
  /// In en, this message translates to:
  /// **'Standard spec (Arabic)'**
  String get fieldItemStandardSpecAr;

  /// No description provided for @fieldItemStandardSpecEn.
  ///
  /// In en, this message translates to:
  /// **'Standard spec (English)'**
  String get fieldItemStandardSpecEn;

  /// No description provided for @fieldItemUnitHelper.
  ///
  /// In en, this message translates to:
  /// **'Only needed for numeric items (mm, bar, °C).'**
  String get fieldItemUnitHelper;

  /// No description provided for @fieldLanguageCode.
  ///
  /// In en, this message translates to:
  /// **'Language code'**
  String get fieldLanguageCode;

  /// No description provided for @fieldLanguageDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get fieldLanguageDirection;

  /// No description provided for @fieldLanguageNativeName.
  ///
  /// In en, this message translates to:
  /// **'Native name'**
  String get fieldLanguageNativeName;

  /// No description provided for @fieldLanguageUiMessagesPath.
  ///
  /// In en, this message translates to:
  /// **'UI messages file'**
  String get fieldLanguageUiMessagesPath;

  /// No description provided for @fieldMeasureDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get fieldMeasureDirection;

  /// No description provided for @fieldMeasureMax.
  ///
  /// In en, this message translates to:
  /// **'Max value'**
  String get fieldMeasureMax;

  /// No description provided for @fieldMeasureMin.
  ///
  /// In en, this message translates to:
  /// **'Min value'**
  String get fieldMeasureMin;

  /// No description provided for @fieldOptionValueCode.
  ///
  /// In en, this message translates to:
  /// **'Value code'**
  String get fieldOptionValueCode;

  /// No description provided for @fieldOptionValueCodeHelper.
  ///
  /// In en, this message translates to:
  /// **'Generated from the label. Change it only if you need a specific code.'**
  String get fieldOptionValueCodeHelper;

  /// No description provided for @fieldOptionValueDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get fieldOptionValueDescription;

  /// No description provided for @fieldOptionValueLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get fieldOptionValueLabel;

  /// No description provided for @fieldReleaseEntityId.
  ///
  /// In en, this message translates to:
  /// **'Entity ID'**
  String get fieldReleaseEntityId;

  /// No description provided for @fieldReleaseEntityType.
  ///
  /// In en, this message translates to:
  /// **'Entity type'**
  String get fieldReleaseEntityType;

  /// No description provided for @fieldReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get fieldReleaseNotes;

  /// No description provided for @fieldTemplateCode.
  ///
  /// In en, this message translates to:
  /// **'Template code'**
  String get fieldTemplateCode;

  /// No description provided for @fieldTemplateDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get fieldTemplateDescription;

  /// No description provided for @fieldTemplateDescriptionAr.
  ///
  /// In en, this message translates to:
  /// **'Description (Arabic)'**
  String get fieldTemplateDescriptionAr;

  /// No description provided for @fieldTemplateDescriptionEn.
  ///
  /// In en, this message translates to:
  /// **'Description (English)'**
  String get fieldTemplateDescriptionEn;

  /// No description provided for @fieldTemplateName.
  ///
  /// In en, this message translates to:
  /// **'Template name'**
  String get fieldTemplateName;

  /// No description provided for @fieldTemplateNameAr.
  ///
  /// In en, this message translates to:
  /// **'Template name (Arabic)'**
  String get fieldTemplateNameAr;

  /// No description provided for @fieldTemplateNameEn.
  ///
  /// In en, this message translates to:
  /// **'Template name (English)'**
  String get fieldTemplateNameEn;

  /// No description provided for @fieldWorkshopAssignedCapacity.
  ///
  /// In en, this message translates to:
  /// **'Assigned capacity'**
  String get fieldWorkshopAssignedCapacity;

  /// No description provided for @fieldWorkshopBays.
  ///
  /// In en, this message translates to:
  /// **'Bays'**
  String get fieldWorkshopBays;

  /// No description provided for @fieldWorkshopBranch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get fieldWorkshopBranch;

  /// No description provided for @fieldWorkshopCapacity.
  ///
  /// In en, this message translates to:
  /// **'Capacity'**
  String get fieldWorkshopCapacity;

  /// No description provided for @fieldWorkshopContactEmail.
  ///
  /// In en, this message translates to:
  /// **'Contact email'**
  String get fieldWorkshopContactEmail;

  /// No description provided for @fieldWorkshopCreatedOn.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get fieldWorkshopCreatedOn;

  /// No description provided for @fieldWorkshopEmailHelper.
  ///
  /// In en, this message translates to:
  /// **'Also the sign-in email for the workshop\'s first administrator.'**
  String get fieldWorkshopEmailHelper;

  /// No description provided for @fieldWorkshopName.
  ///
  /// In en, this message translates to:
  /// **'Workshop name'**
  String get fieldWorkshopName;

  /// No description provided for @fieldWorkshopTimezone.
  ///
  /// In en, this message translates to:
  /// **'Timezone'**
  String get fieldWorkshopTimezone;

  /// No description provided for @filterAllCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get filterAllCategories;

  /// No description provided for @filterAuditAction.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get filterAuditAction;

  /// No description provided for @filterAuditActor.
  ///
  /// In en, this message translates to:
  /// **'Actor'**
  String get filterAuditActor;

  /// No description provided for @filterAuditDateFrom.
  ///
  /// In en, this message translates to:
  /// **'From date'**
  String get filterAuditDateFrom;

  /// No description provided for @filterAuditDateTo.
  ///
  /// In en, this message translates to:
  /// **'To date'**
  String get filterAuditDateTo;

  /// No description provided for @filterAuditEntityType.
  ///
  /// In en, this message translates to:
  /// **'Entity type'**
  String get filterAuditEntityType;

  /// No description provided for @filterAuditNewestFirst.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get filterAuditNewestFirst;

  /// No description provided for @filterAuditOldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get filterAuditOldestFirst;

  /// No description provided for @filterAuditSearch.
  ///
  /// In en, this message translates to:
  /// **'Search audit events'**
  String get filterAuditSearch;

  /// No description provided for @filterCategory.
  ///
  /// In en, this message translates to:
  /// **'Category filter'**
  String get filterCategory;

  /// No description provided for @filterCategorySearch.
  ///
  /// In en, this message translates to:
  /// **'Search categories'**
  String get filterCategorySearch;

  /// No description provided for @filterContentActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get filterContentActive;

  /// No description provided for @filterContentAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterContentAll;

  /// No description provided for @filterContentMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get filterContentMissing;

  /// No description provided for @filterContentPending.
  ///
  /// In en, this message translates to:
  /// **'Pending activation'**
  String get filterContentPending;

  /// No description provided for @filterOptionSetsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search option sets'**
  String get filterOptionSetsSearch;

  /// No description provided for @filterOptionSetsSearchChecklist.
  ///
  /// In en, this message translates to:
  /// **'Search checklist sets'**
  String get filterOptionSetsSearchChecklist;

  /// No description provided for @filterOptionSetsSearchEnums.
  ///
  /// In en, this message translates to:
  /// **'Search enums'**
  String get filterOptionSetsSearchEnums;

  /// No description provided for @filterOptionSetsSearchStatuses.
  ///
  /// In en, this message translates to:
  /// **'Search statuses'**
  String get filterOptionSetsSearchStatuses;

  /// No description provided for @filterOptionValuesSearch.
  ///
  /// In en, this message translates to:
  /// **'Search values'**
  String get filterOptionValuesSearch;

  /// No description provided for @filterQueueMissingOnly.
  ///
  /// In en, this message translates to:
  /// **'Missing only'**
  String get filterQueueMissingOnly;

  /// No description provided for @filterQueueSearch.
  ///
  /// In en, this message translates to:
  /// **'Search translations'**
  String get filterQueueSearch;

  /// No description provided for @filterTemplateSearchCategories.
  ///
  /// In en, this message translates to:
  /// **'Search categories'**
  String get filterTemplateSearchCategories;

  /// No description provided for @filterTemplateSearchCategoryItems.
  ///
  /// In en, this message translates to:
  /// **'Filter items in this category'**
  String get filterTemplateSearchCategoryItems;

  /// No description provided for @filterTemplateSearchItems.
  ///
  /// In en, this message translates to:
  /// **'Search items'**
  String get filterTemplateSearchItems;

  /// No description provided for @filterUiMessagesReviewAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterUiMessagesReviewAll;

  /// No description provided for @filterUiMessagesReviewChanged.
  ///
  /// In en, this message translates to:
  /// **'Changed'**
  String get filterUiMessagesReviewChanged;

  /// No description provided for @filterUiMessagesReviewMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get filterUiMessagesReviewMissing;

  /// No description provided for @filterUiMessagesReviewSearch.
  ///
  /// In en, this message translates to:
  /// **'Search keys or text'**
  String get filterUiMessagesReviewSearch;

  /// No description provided for @filterUiMessagesReviewUntranslated.
  ///
  /// In en, this message translates to:
  /// **'Untranslated'**
  String get filterUiMessagesReviewUntranslated;

  /// No description provided for @filterWorkshopsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search workshops by name, branch, or status'**
  String get filterWorkshopsSearch;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @headerAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get headerAccount;

  /// No description provided for @headerHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get headerHelp;

  /// No description provided for @headerHelpBody.
  ///
  /// In en, this message translates to:
  /// **'Contact platform support or read the admin guide.'**
  String get headerHelpBody;

  /// No description provided for @headerHelpContact.
  ///
  /// In en, this message translates to:
  /// **'support@truereport.test'**
  String get headerHelpContact;

  /// No description provided for @headerHelpDocs.
  ///
  /// In en, this message translates to:
  /// **'Open admin guide'**
  String get headerHelpDocs;

  /// No description provided for @headerHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help & support'**
  String get headerHelpTitle;

  /// No description provided for @headerLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get headerLanguage;

  /// No description provided for @headerLanguageSelector.
  ///
  /// In en, this message translates to:
  /// **'Select language'**
  String get headerLanguageSelector;

  /// No description provided for @headerNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get headerNotifications;

  /// No description provided for @headerNotificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get headerNotificationsEmpty;

  /// No description provided for @headerNotificationsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re all caught up. New platform alerts will appear here.'**
  String get headerNotificationsEmptyBody;

  /// No description provided for @headerNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get headerNotificationsTitle;

  /// No description provided for @headerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search platform assets, specs, workshop nodes...'**
  String get headerSearchHint;

  /// No description provided for @headerSearchHintCompact.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get headerSearchHintCompact;

  /// No description provided for @headerSwitchToArabic.
  ///
  /// In en, this message translates to:
  /// **'Switch to Arabic'**
  String get headerSwitchToArabic;

  /// No description provided for @headerSwitchToEnglish.
  ///
  /// In en, this message translates to:
  /// **'Switch to English'**
  String get headerSwitchToEnglish;

  /// No description provided for @headerTitle.
  ///
  /// In en, this message translates to:
  /// **'Platform Admin'**
  String get headerTitle;

  /// Source JSON key "header.userMenuLanguage" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Language: {name} · Change'**
  String headerUserMenuLanguage(String name);

  /// No description provided for @healthCheckMeasurementBandsDescription.
  ///
  /// In en, this message translates to:
  /// **'Bands are contiguous and non-overlapping'**
  String get healthCheckMeasurementBandsDescription;

  /// No description provided for @healthCheckMeasurementBandsLabel.
  ///
  /// In en, this message translates to:
  /// **'Measurement bands'**
  String get healthCheckMeasurementBandsLabel;

  /// No description provided for @healthCheckNumericMeasurementsDescription.
  ///
  /// In en, this message translates to:
  /// **'Numeric items have measurement bands'**
  String get healthCheckNumericMeasurementsDescription;

  /// No description provided for @healthCheckNumericMeasurementsLabel.
  ///
  /// In en, this message translates to:
  /// **'Numeric measurements'**
  String get healthCheckNumericMeasurementsLabel;

  /// No description provided for @healthCheckRetiredOptionsDescription.
  ///
  /// In en, this message translates to:
  /// **'No retired option values are referenced'**
  String get healthCheckRetiredOptionsDescription;

  /// No description provided for @healthCheckRetiredOptionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Retired options'**
  String get healthCheckRetiredOptionsLabel;

  /// No description provided for @healthCheckSafetyEvidenceDescription.
  ///
  /// In en, this message translates to:
  /// **'Safety-critical items have FAIL evidence rules'**
  String get healthCheckSafetyEvidenceDescription;

  /// No description provided for @healthCheckSafetyEvidenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Safety evidence'**
  String get healthCheckSafetyEvidenceLabel;

  /// No description provided for @healthCheckTemplateItemsDescription.
  ///
  /// In en, this message translates to:
  /// **'Template versions contain items'**
  String get healthCheckTemplateItemsDescription;

  /// No description provided for @healthCheckTemplateItemsLabel.
  ///
  /// In en, this message translates to:
  /// **'Template items'**
  String get healthCheckTemplateItemsLabel;

  /// No description provided for @healthCheckTranslationsDescription.
  ///
  /// In en, this message translates to:
  /// **'Required content translations are present'**
  String get healthCheckTranslationsDescription;

  /// No description provided for @healthCheckTranslationsLabel.
  ///
  /// In en, this message translates to:
  /// **'Translations'**
  String get healthCheckTranslationsLabel;

  /// No description provided for @helpStepBasics.
  ///
  /// In en, this message translates to:
  /// **'Define the item identity and behavior.'**
  String get helpStepBasics;

  /// No description provided for @helpStepContent.
  ///
  /// In en, this message translates to:
  /// **'Write English instructions. Add translations in the Language Workspace.'**
  String get helpStepContent;

  /// No description provided for @helpStepEvidence.
  ///
  /// In en, this message translates to:
  /// **'Set the minimum photo, video, and note evidence.'**
  String get helpStepEvidence;

  /// No description provided for @helpStepIssueOptions.
  ///
  /// In en, this message translates to:
  /// **'Define the fields technicians fill when they find an issue.'**
  String get helpStepIssueOptions;

  /// No description provided for @helpStepMeasurements.
  ///
  /// In en, this message translates to:
  /// **'Map measurement ranges to results. No scores.'**
  String get helpStepMeasurements;

  /// No description provided for @helpStepReview.
  ///
  /// In en, this message translates to:
  /// **'Review everything, save a draft, or publish.'**
  String get helpStepReview;

  /// No description provided for @jobsAcknowledge.
  ///
  /// In en, this message translates to:
  /// **'Record receipt'**
  String get jobsAcknowledge;

  /// No description provided for @jobsClose.
  ///
  /// In en, this message translates to:
  /// **'Close job'**
  String get jobsClose;

  /// No description provided for @jobsHistory.
  ///
  /// In en, this message translates to:
  /// **'Job activity'**
  String get jobsHistory;

  /// No description provided for @jobsReceiptReason.
  ///
  /// In en, this message translates to:
  /// **'How did the customer confirm receipt?'**
  String get jobsReceiptReason;

  /// No description provided for @jobsStatusClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get jobsStatusClosed;

  /// No description provided for @kpiChecklistHealth.
  ///
  /// In en, this message translates to:
  /// **'Checklist health'**
  String get kpiChecklistHealth;

  /// No description provided for @kpiJobsActive.
  ///
  /// In en, this message translates to:
  /// **'Active jobs'**
  String get kpiJobsActive;

  /// No description provided for @kpiLanguagesLive.
  ///
  /// In en, this message translates to:
  /// **'Languages live'**
  String get kpiLanguagesLive;

  /// No description provided for @kpiReportsPublished.
  ///
  /// In en, this message translates to:
  /// **'Published reports'**
  String get kpiReportsPublished;

  /// No description provided for @kpiReviewsPending.
  ///
  /// In en, this message translates to:
  /// **'Pending reviews'**
  String get kpiReviewsPending;

  /// No description provided for @kpiTechnicians.
  ///
  /// In en, this message translates to:
  /// **'Technicians'**
  String get kpiTechnicians;

  /// No description provided for @kpiWorkshopsActive.
  ///
  /// In en, this message translates to:
  /// **'Active workshops'**
  String get kpiWorkshopsActive;

  /// No description provided for @kpiWorkshopsTotal.
  ///
  /// In en, this message translates to:
  /// **'Total workshops'**
  String get kpiWorkshopsTotal;

  /// No description provided for @labelDirectionLtr.
  ///
  /// In en, this message translates to:
  /// **'LTR'**
  String get labelDirectionLtr;

  /// No description provided for @labelDirectionRtl.
  ///
  /// In en, this message translates to:
  /// **'RTL'**
  String get labelDirectionRtl;

  /// No description provided for @labelEntityTypeCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get labelEntityTypeCategory;

  /// No description provided for @labelEntityTypeItem.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get labelEntityTypeItem;

  /// No description provided for @labelEntityTypeScoringRule.
  ///
  /// In en, this message translates to:
  /// **'Scoring rule'**
  String get labelEntityTypeScoringRule;

  /// No description provided for @labelEntityTypeTemplate.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get labelEntityTypeTemplate;

  /// No description provided for @labelEvidenceTypeDocument.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get labelEvidenceTypeDocument;

  /// No description provided for @labelEvidenceTypeNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get labelEvidenceTypeNone;

  /// No description provided for @labelEvidenceTypePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get labelEvidenceTypePhoto;

  /// No description provided for @labelEvidenceTypeVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get labelEvidenceTypeVideo;

  /// No description provided for @labelInputTypeBoolean.
  ///
  /// In en, this message translates to:
  /// **'Boolean'**
  String get labelInputTypeBoolean;

  /// No description provided for @labelInputTypeMultiSelect.
  ///
  /// In en, this message translates to:
  /// **'Multi-select'**
  String get labelInputTypeMultiSelect;

  /// No description provided for @labelInputTypeNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get labelInputTypeNumber;

  /// No description provided for @labelInputTypeSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get labelInputTypeSelect;

  /// No description provided for @labelInputTypeText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get labelInputTypeText;

  /// No description provided for @labelMeasureDirectionHigherIsBetter.
  ///
  /// In en, this message translates to:
  /// **'Higher is better'**
  String get labelMeasureDirectionHigherIsBetter;

  /// No description provided for @labelMeasureDirectionLowerIsBetter.
  ///
  /// In en, this message translates to:
  /// **'Lower is better'**
  String get labelMeasureDirectionLowerIsBetter;

  /// No description provided for @labelNamespace.
  ///
  /// In en, this message translates to:
  /// **'Namespace'**
  String get labelNamespace;

  /// No description provided for @labelOptionValue.
  ///
  /// In en, this message translates to:
  /// **'Option value'**
  String get labelOptionValue;

  /// No description provided for @labelResultCodeAttentionRecommended.
  ///
  /// In en, this message translates to:
  /// **'Attention recommended'**
  String get labelResultCodeAttentionRecommended;

  /// No description provided for @labelResultCodeDefectFound.
  ///
  /// In en, this message translates to:
  /// **'Defect found'**
  String get labelResultCodeDefectFound;

  /// No description provided for @labelResultCodeNoIssueObserved.
  ///
  /// In en, this message translates to:
  /// **'No issue observed'**
  String get labelResultCodeNoIssueObserved;

  /// No description provided for @labelUiMessages.
  ///
  /// In en, this message translates to:
  /// **'UI Messages'**
  String get labelUiMessages;

  /// No description provided for @languageWorkspaceButtonActivate.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get languageWorkspaceButtonActivate;

  /// No description provided for @languageWorkspaceButtonApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get languageWorkspaceButtonApprove;

  /// No description provided for @languageWorkspaceButtonBulkApprove.
  ///
  /// In en, this message translates to:
  /// **'Bulk approve'**
  String get languageWorkspaceButtonBulkApprove;

  /// No description provided for @languageWorkspaceButtonClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get languageWorkspaceButtonClearSelection;

  /// No description provided for @languageWorkspaceButtonDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get languageWorkspaceButtonDeactivate;

  /// No description provided for @languageWorkspaceButtonDeleteOrRetire.
  ///
  /// In en, this message translates to:
  /// **'Delete or retire'**
  String get languageWorkspaceButtonDeleteOrRetire;

  /// No description provided for @languageWorkspaceButtonEditMetadata.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata'**
  String get languageWorkspaceButtonEditMetadata;

  /// No description provided for @languageWorkspaceButtonGenerateAll.
  ///
  /// In en, this message translates to:
  /// **'Generate all'**
  String get languageWorkspaceButtonGenerateAll;

  /// No description provided for @languageWorkspaceButtonGenerateEntity.
  ///
  /// In en, this message translates to:
  /// **'Generate for this entity'**
  String get languageWorkspaceButtonGenerateEntity;

  /// No description provided for @languageWorkspaceButtonGenerateUiText.
  ///
  /// In en, this message translates to:
  /// **'Generate UI text'**
  String get languageWorkspaceButtonGenerateUiText;

  /// No description provided for @languageWorkspaceButtonManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get languageWorkspaceButtonManage;

  /// No description provided for @languageWorkspaceButtonOpenSource.
  ///
  /// In en, this message translates to:
  /// **'Open source editor'**
  String get languageWorkspaceButtonOpenSource;

  /// No description provided for @languageWorkspaceButtonPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get languageWorkspaceButtonPublish;

  /// No description provided for @languageWorkspaceButtonReopen.
  ///
  /// In en, this message translates to:
  /// **'Reopen'**
  String get languageWorkspaceButtonReopen;

  /// No description provided for @languageWorkspaceButtonReorder.
  ///
  /// In en, this message translates to:
  /// **'Reorder'**
  String get languageWorkspaceButtonReorder;

  /// No description provided for @languageWorkspaceButtonRetire.
  ///
  /// In en, this message translates to:
  /// **'Retire'**
  String get languageWorkspaceButtonRetire;

  /// No description provided for @languageWorkspaceButtonSetDefault.
  ///
  /// In en, this message translates to:
  /// **'Set default'**
  String get languageWorkspaceButtonSetDefault;

  /// No description provided for @languageWorkspaceButtonValidate.
  ///
  /// In en, this message translates to:
  /// **'Validate'**
  String get languageWorkspaceButtonValidate;

  /// No description provided for @languageWorkspaceContentNoItems.
  ///
  /// In en, this message translates to:
  /// **'No content items for this entity.'**
  String get languageWorkspaceContentNoItems;

  /// No description provided for @languageWorkspaceContentProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get languageWorkspaceContentProgress;

  /// No description provided for @languageWorkspaceContentSelectRow.
  ///
  /// In en, this message translates to:
  /// **'Select row'**
  String get languageWorkspaceContentSelectRow;

  /// No description provided for @languageWorkspaceContentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Translate the source text and approve it before publishing.'**
  String get languageWorkspaceContentSubtitle;

  /// No description provided for @languageWorkspaceContentTitle.
  ///
  /// In en, this message translates to:
  /// **'Content translations'**
  String get languageWorkspaceContentTitle;

  /// No description provided for @languageWorkspaceDialogDeleteOrRetire.
  ///
  /// In en, this message translates to:
  /// **'Delete or retire this language?'**
  String get languageWorkspaceDialogDeleteOrRetire;

  /// No description provided for @languageWorkspaceDialogDeleteOrRetireBody.
  ///
  /// In en, this message translates to:
  /// **'Languages used by content or jobs are retired instead of deleted. Reported data is never removed.'**
  String get languageWorkspaceDialogDeleteOrRetireBody;

  /// No description provided for @languageWorkspaceDialogEditMetadata.
  ///
  /// In en, this message translates to:
  /// **'Edit language metadata'**
  String get languageWorkspaceDialogEditMetadata;

  /// No description provided for @languageWorkspaceDialogReopen.
  ///
  /// In en, this message translates to:
  /// **'Reopen this language?'**
  String get languageWorkspaceDialogReopen;

  /// No description provided for @languageWorkspaceDialogReopenBody.
  ///
  /// In en, this message translates to:
  /// **'Reopening makes the language available for review again.'**
  String get languageWorkspaceDialogReopenBody;

  /// No description provided for @languageWorkspaceDialogRetire.
  ///
  /// In en, this message translates to:
  /// **'Retire this language?'**
  String get languageWorkspaceDialogRetire;

  /// No description provided for @languageWorkspaceDialogRetireBody.
  ///
  /// In en, this message translates to:
  /// **'Retiring keeps existing reports intact but hides the language from selection.'**
  String get languageWorkspaceDialogRetireBody;

  /// No description provided for @languageWorkspaceFieldApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get languageWorkspaceFieldApproved;

  /// No description provided for @languageWorkspaceFieldChanged.
  ///
  /// In en, this message translates to:
  /// **'Changed'**
  String get languageWorkspaceFieldChanged;

  /// No description provided for @languageWorkspaceFieldContentCoverage.
  ///
  /// In en, this message translates to:
  /// **'Content coverage'**
  String get languageWorkspaceFieldContentCoverage;

  /// No description provided for @languageWorkspaceFieldDefaultFlag.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get languageWorkspaceFieldDefaultFlag;

  /// No description provided for @languageWorkspaceFieldFailedKeys.
  ///
  /// In en, this message translates to:
  /// **'Failed keys'**
  String get languageWorkspaceFieldFailedKeys;

  /// No description provided for @languageWorkspaceFieldGenerationStatus.
  ///
  /// In en, this message translates to:
  /// **'Generation status'**
  String get languageWorkspaceFieldGenerationStatus;

  /// No description provided for @languageWorkspaceFieldLastGenerated.
  ///
  /// In en, this message translates to:
  /// **'Last generated'**
  String get languageWorkspaceFieldLastGenerated;

  /// No description provided for @languageWorkspaceFieldLastPublished.
  ///
  /// In en, this message translates to:
  /// **'Last published'**
  String get languageWorkspaceFieldLastPublished;

  /// No description provided for @languageWorkspaceFieldLastReviewed.
  ///
  /// In en, this message translates to:
  /// **'Last reviewed'**
  String get languageWorkspaceFieldLastReviewed;

  /// No description provided for @languageWorkspaceFieldMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get languageWorkspaceFieldMissing;

  /// No description provided for @languageWorkspaceFieldReadiness.
  ///
  /// In en, this message translates to:
  /// **'Readiness'**
  String get languageWorkspaceFieldReadiness;

  /// No description provided for @languageWorkspaceFieldSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get languageWorkspaceFieldSelect;

  /// No description provided for @languageWorkspaceFieldTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get languageWorkspaceFieldTotal;

  /// No description provided for @languageWorkspaceFieldUiTextCoverage.
  ///
  /// In en, this message translates to:
  /// **'UI text coverage'**
  String get languageWorkspaceFieldUiTextCoverage;

  /// No description provided for @languageWorkspaceFilterFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get languageWorkspaceFilterFailed;

  /// No description provided for @languageWorkspaceGenerationCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get languageWorkspaceGenerationCompleted;

  /// No description provided for @languageWorkspaceGenerationFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get languageWorkspaceGenerationFailed;

  /// No description provided for @languageWorkspaceGenerationIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get languageWorkspaceGenerationIdle;

  /// No description provided for @languageWorkspaceGenerationRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get languageWorkspaceGenerationRunning;

  /// No description provided for @languageWorkspaceGenerationSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get languageWorkspaceGenerationSkipped;

  /// No description provided for @languageWorkspaceHeaderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage UI text, content, readiness, and publishing for this language.'**
  String get languageWorkspaceHeaderSubtitle;

  /// No description provided for @languageWorkspaceOverviewBlockers.
  ///
  /// In en, this message translates to:
  /// **'Blockers'**
  String get languageWorkspaceOverviewBlockers;

  /// No description provided for @languageWorkspaceOverviewContent.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get languageWorkspaceOverviewContent;

  /// No description provided for @languageWorkspaceOverviewGeneration.
  ///
  /// In en, this message translates to:
  /// **'Generation job'**
  String get languageWorkspaceOverviewGeneration;

  /// No description provided for @languageWorkspaceOverviewGenerationIdle.
  ///
  /// In en, this message translates to:
  /// **'No generation job has run yet.'**
  String get languageWorkspaceOverviewGenerationIdle;

  /// No description provided for @languageWorkspaceOverviewNoBlockers.
  ///
  /// In en, this message translates to:
  /// **'No blockers. This language is ready to publish.'**
  String get languageWorkspaceOverviewNoBlockers;

  /// No description provided for @languageWorkspaceOverviewNoBlockersLive.
  ///
  /// In en, this message translates to:
  /// **'No blockers. Language is live.'**
  String get languageWorkspaceOverviewNoBlockersLive;

  /// No description provided for @languageWorkspaceOverviewOpenTab.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get languageWorkspaceOverviewOpenTab;

  /// No description provided for @languageWorkspaceOverviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Readiness, content coverage, and blockers for this language.'**
  String get languageWorkspaceOverviewSubtitle;

  /// No description provided for @languageWorkspaceOverviewUiText.
  ///
  /// In en, this message translates to:
  /// **'UI text'**
  String get languageWorkspaceOverviewUiText;

  /// No description provided for @languageWorkspacePublishActiveGeneration.
  ///
  /// In en, this message translates to:
  /// **'A generation job is still running.'**
  String get languageWorkspacePublishActiveGeneration;

  /// No description provided for @languageWorkspacePublishBlocked.
  ///
  /// In en, this message translates to:
  /// **'Publishing is blocked'**
  String get languageWorkspacePublishBlocked;

  /// No description provided for @languageWorkspacePublishCount.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get languageWorkspacePublishCount;

  /// No description provided for @languageWorkspacePublishMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get languageWorkspacePublishMessage;

  /// No description provided for @languageWorkspacePublishNoBlockers.
  ///
  /// In en, this message translates to:
  /// **'No blockers'**
  String get languageWorkspacePublishNoBlockers;

  /// No description provided for @languageWorkspacePublishReady.
  ///
  /// In en, this message translates to:
  /// **'All required UI text and content are approved.'**
  String get languageWorkspacePublishReady;

  /// No description provided for @languageWorkspacePublishSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Publishing stays disabled until UI text and all content are approved.'**
  String get languageWorkspacePublishSubtitle;

  /// No description provided for @languageWorkspacePublishTab.
  ///
  /// In en, this message translates to:
  /// **'Tab'**
  String get languageWorkspacePublishTab;

  /// No description provided for @languageWorkspacePublishTitle.
  ///
  /// In en, this message translates to:
  /// **'Publish and blockers'**
  String get languageWorkspacePublishTitle;

  /// Source JSON key "languageWorkspace.selectedCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String languageWorkspaceSelectedCount(String count);

  /// No description provided for @languageWorkspaceTabCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get languageWorkspaceTabCategories;

  /// No description provided for @languageWorkspaceTabChecklistItems.
  ///
  /// In en, this message translates to:
  /// **'Checklist Items'**
  String get languageWorkspaceTabChecklistItems;

  /// No description provided for @languageWorkspaceTabDocumentTypes.
  ///
  /// In en, this message translates to:
  /// **'Document Types'**
  String get languageWorkspaceTabDocumentTypes;

  /// No description provided for @languageWorkspaceTabIssueFields.
  ///
  /// In en, this message translates to:
  /// **'Issue Fields'**
  String get languageWorkspaceTabIssueFields;

  /// No description provided for @languageWorkspaceTabOptionSets.
  ///
  /// In en, this message translates to:
  /// **'Option Sets'**
  String get languageWorkspaceTabOptionSets;

  /// No description provided for @languageWorkspaceTabOptionValues.
  ///
  /// In en, this message translates to:
  /// **'Option Values'**
  String get languageWorkspaceTabOptionValues;

  /// No description provided for @languageWorkspaceTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get languageWorkspaceTabOverview;

  /// No description provided for @languageWorkspaceTabPublishBlockers.
  ///
  /// In en, this message translates to:
  /// **'Publish / Blockers'**
  String get languageWorkspaceTabPublishBlockers;

  /// No description provided for @languageWorkspaceTabTemplates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get languageWorkspaceTabTemplates;

  /// No description provided for @languageWorkspaceTabUiText.
  ///
  /// In en, this message translates to:
  /// **'App UI Text'**
  String get languageWorkspaceTabUiText;

  /// No description provided for @languageWorkspaceToastActivated.
  ///
  /// In en, this message translates to:
  /// **'Language activated.'**
  String get languageWorkspaceToastActivated;

  /// No description provided for @languageWorkspaceToastApproved.
  ///
  /// In en, this message translates to:
  /// **'Translations approved.'**
  String get languageWorkspaceToastApproved;

  /// No description provided for @languageWorkspaceToastDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Language deactivated.'**
  String get languageWorkspaceToastDeactivated;

  /// No description provided for @languageWorkspaceToastDefaultSet.
  ///
  /// In en, this message translates to:
  /// **'Default language updated.'**
  String get languageWorkspaceToastDefaultSet;

  /// No description provided for @languageWorkspaceToastDeletedOrRetired.
  ///
  /// In en, this message translates to:
  /// **'Language retired because it is still referenced.'**
  String get languageWorkspaceToastDeletedOrRetired;

  /// No description provided for @languageWorkspaceToastGenerationRetried.
  ///
  /// In en, this message translates to:
  /// **'Retrying failed keys.'**
  String get languageWorkspaceToastGenerationRetried;

  /// No description provided for @languageWorkspaceToastGenerationStarted.
  ///
  /// In en, this message translates to:
  /// **'Generation started.'**
  String get languageWorkspaceToastGenerationStarted;

  /// No description provided for @languageWorkspaceToastNoFailedKeys.
  ///
  /// In en, this message translates to:
  /// **'No failed keys to retry.'**
  String get languageWorkspaceToastNoFailedKeys;

  /// No description provided for @languageWorkspaceToastNothingToSave.
  ///
  /// In en, this message translates to:
  /// **'Nothing to save.'**
  String get languageWorkspaceToastNothingToSave;

  /// No description provided for @languageWorkspaceToastPublished.
  ///
  /// In en, this message translates to:
  /// **'Language published.'**
  String get languageWorkspaceToastPublished;

  /// No description provided for @languageWorkspaceToastReopened.
  ///
  /// In en, this message translates to:
  /// **'Language reopened.'**
  String get languageWorkspaceToastReopened;

  /// No description provided for @languageWorkspaceToastReordered.
  ///
  /// In en, this message translates to:
  /// **'Language order updated.'**
  String get languageWorkspaceToastReordered;

  /// No description provided for @languageWorkspaceToastRetired.
  ///
  /// In en, this message translates to:
  /// **'Language retired.'**
  String get languageWorkspaceToastRetired;

  /// No description provided for @languageWorkspaceToastSaved.
  ///
  /// In en, this message translates to:
  /// **'Translation saved.'**
  String get languageWorkspaceToastSaved;

  /// No description provided for @languageWorkspaceToastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Language updated.'**
  String get languageWorkspaceToastUpdated;

  /// No description provided for @languageWorkspaceToastValidated.
  ///
  /// In en, this message translates to:
  /// **'Readiness refreshed.'**
  String get languageWorkspaceToastValidated;

  /// No description provided for @languageWorkspaceUiTextPlaceholderMismatch.
  ///
  /// In en, this message translates to:
  /// **'Placeholder mismatch'**
  String get languageWorkspaceUiTextPlaceholderMismatch;

  /// No description provided for @languageWorkspaceUiTextSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review and approve the static app text for this language.'**
  String get languageWorkspaceUiTextSubtitle;

  /// No description provided for @languageWorkspaceUiTextTitle.
  ///
  /// In en, this message translates to:
  /// **'App UI Text'**
  String get languageWorkspaceUiTextTitle;

  /// No description provided for @languagesAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add language'**
  String get languagesAddButton;

  /// No description provided for @languagesAddErrorCodeDefault.
  ///
  /// In en, this message translates to:
  /// **'English is the default language and is always available.'**
  String get languagesAddErrorCodeDefault;

  /// No description provided for @languagesAddErrorCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use a lowercase language tag such as de or pt-br.'**
  String get languagesAddErrorCodeInvalid;

  /// No description provided for @languagesAddErrorCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a language code.'**
  String get languagesAddErrorCodeRequired;

  /// No description provided for @languagesAddErrorDefault.
  ///
  /// In en, this message translates to:
  /// **'The default language cannot be added again.'**
  String get languagesAddErrorDefault;

  /// No description provided for @languagesAddErrorExists.
  ///
  /// In en, this message translates to:
  /// **'This language is already live. Open it from the list to manage its translations.'**
  String get languagesAddErrorExists;

  /// No description provided for @languagesAddErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Could not add the language. Try again.'**
  String get languagesAddErrorGeneric;

  /// No description provided for @languagesAddErrorNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the language name in its own script.'**
  String get languagesAddErrorNameRequired;

  /// No description provided for @languagesAddFieldCode.
  ///
  /// In en, this message translates to:
  /// **'Language code'**
  String get languagesAddFieldCode;

  /// No description provided for @languagesAddFieldCodeHelper.
  ///
  /// In en, this message translates to:
  /// **'Lowercase BCP-47 tag, for example de or pt-br.'**
  String get languagesAddFieldCodeHelper;

  /// No description provided for @languagesAddFieldCodeHint.
  ///
  /// In en, this message translates to:
  /// **'de'**
  String get languagesAddFieldCodeHint;

  /// No description provided for @languagesAddFieldDirection.
  ///
  /// In en, this message translates to:
  /// **'Text direction'**
  String get languagesAddFieldDirection;

  /// No description provided for @languagesAddFieldNativeName.
  ///
  /// In en, this message translates to:
  /// **'Native name'**
  String get languagesAddFieldNativeName;

  /// No description provided for @languagesAddFieldNativeNameHint.
  ///
  /// In en, this message translates to:
  /// **'Deutsch'**
  String get languagesAddFieldNativeNameHint;

  /// No description provided for @languagesAddSearch.
  ///
  /// In en, this message translates to:
  /// **'Search languages'**
  String get languagesAddSearch;

  /// No description provided for @languagesAddSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No languages match your search.'**
  String get languagesAddSearchEmpty;

  /// No description provided for @languagesAddSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Type a language name or code'**
  String get languagesAddSearchHint;

  /// No description provided for @languagesAddSubmit.
  ///
  /// In en, this message translates to:
  /// **'Add language'**
  String get languagesAddSubmit;

  /// Source JSON key "languagesAddSubmitNamed" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Add {language}'**
  String languagesAddSubmitNamed(String language);

  /// No description provided for @languagesAddToastReady.
  ///
  /// In en, this message translates to:
  /// **'Language ready. Add translations to complete setup.'**
  String get languagesAddToastReady;

  /// No description provided for @languagesBlockersLabel.
  ///
  /// In en, this message translates to:
  /// **'Blockers'**
  String get languagesBlockersLabel;

  /// No description provided for @languagesCardNoContent.
  ///
  /// In en, this message translates to:
  /// **'No content translations yet. Use Content review to generate them.'**
  String get languagesCardNoContent;

  /// No description provided for @languagesContentDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get languagesContentDetails;

  /// Source JSON key "languagesCountMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} languages'**
  String languagesCountMany(String count);

  /// Source JSON key "languagesCountOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} language'**
  String languagesCountOne(String count);

  /// No description provided for @languagesCoverageDetails.
  ///
  /// In en, this message translates to:
  /// **'Coverage details'**
  String get languagesCoverageDetails;

  /// No description provided for @languagesEmptyTargetBody.
  ///
  /// In en, this message translates to:
  /// **'Add a language from the catalog to start translating UI messages and content.'**
  String get languagesEmptyTargetBody;

  /// No description provided for @languagesEmptyTargetTitle.
  ///
  /// In en, this message translates to:
  /// **'No target languages yet'**
  String get languagesEmptyTargetTitle;

  /// Source JSON key "languagesLiveCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} live'**
  String languagesLiveCount(String count);

  /// Source JSON key "languagesMoreBlockers" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String languagesMoreBlockers(String count);

  /// No description provided for @languagesOpenReviewDesk.
  ///
  /// In en, this message translates to:
  /// **'Open review desk'**
  String get languagesOpenReviewDesk;

  /// No description provided for @languagesOverallReadiness.
  ///
  /// In en, this message translates to:
  /// **'Overall readiness'**
  String get languagesOverallReadiness;

  /// No description provided for @languagesRegistryNoCatalog.
  ///
  /// In en, this message translates to:
  /// **'No Platform Admin UI catalog file — this console uses English.'**
  String get languagesRegistryNoCatalog;

  /// No description provided for @languagesRegistryNotice.
  ///
  /// In en, this message translates to:
  /// **'Interface text ships as JSON catalogs per app. Content translations are managed in Content review.'**
  String get languagesRegistryNotice;

  /// No description provided for @languagesRegistryStatus.
  ///
  /// In en, this message translates to:
  /// **'Registry status'**
  String get languagesRegistryStatus;

  /// No description provided for @languagesRegistrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'These languages exist in the backend registry but have no Platform Admin UI catalog file. This console falls back to English for their interface.'**
  String get languagesRegistrySubtitle;

  /// No description provided for @languagesRegistryTitle.
  ///
  /// In en, this message translates to:
  /// **'Registered languages'**
  String get languagesRegistryTitle;

  /// No description provided for @languagesRetireAction.
  ///
  /// In en, this message translates to:
  /// **'Retire language'**
  String get languagesRetireAction;

  /// No description provided for @languagesRetireBody.
  ///
  /// In en, this message translates to:
  /// **'Translations and reports are kept. The language is hidden from selection and can be added again later.'**
  String get languagesRetireBody;

  /// No description provided for @languagesRetireConfirm.
  ///
  /// In en, this message translates to:
  /// **'Retire language'**
  String get languagesRetireConfirm;

  /// No description provided for @languagesRetireErrorDefault.
  ///
  /// In en, this message translates to:
  /// **'The default language cannot be retired.'**
  String get languagesRetireErrorDefault;

  /// No description provided for @languagesRetireErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Could not retire the language. Try again.'**
  String get languagesRetireErrorGeneric;

  /// No description provided for @languagesRetireErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This language is no longer in the registry.'**
  String get languagesRetireErrorNotFound;

  /// No description provided for @languagesRetireTitle.
  ///
  /// In en, this message translates to:
  /// **'Retire this language?'**
  String get languagesRetireTitle;

  /// No description provided for @languagesRetireToast.
  ///
  /// In en, this message translates to:
  /// **'Language retired.'**
  String get languagesRetireToast;

  /// No description provided for @languagesReviewAction.
  ///
  /// In en, this message translates to:
  /// **'Review translations'**
  String get languagesReviewAction;

  /// No description provided for @languagesSourceLanguage.
  ///
  /// In en, this message translates to:
  /// **'Source language for content translations.'**
  String get languagesSourceLanguage;

  /// Source JSON key "languagesTranslatingCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} translating'**
  String languagesTranslatingCount(String count);

  /// No description provided for @legacyStandard.
  ///
  /// In en, this message translates to:
  /// **'Legacy standard'**
  String get legacyStandard;

  /// No description provided for @legacyToolPickFromList.
  ///
  /// In en, this message translates to:
  /// **'Legacy tool — pick from the list'**
  String get legacyToolPickFromList;

  /// No description provided for @legacyUnitPickFromList.
  ///
  /// In en, this message translates to:
  /// **'Legacy unit — pick from the list'**
  String get legacyUnitPickFromList;

  /// No description provided for @loginAppName.
  ///
  /// In en, this message translates to:
  /// **'TrueReport'**
  String get loginAppName;

  /// No description provided for @loginAuthorizedEyebrow.
  ///
  /// In en, this message translates to:
  /// **'AUTHORIZED ACCESS ONLY'**
  String get loginAuthorizedEyebrow;

  /// No description provided for @loginChallengeBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit verification code from your security authenticator.'**
  String get loginChallengeBody;

  /// No description provided for @loginChallengeTitle.
  ///
  /// In en, this message translates to:
  /// **'Two-Factor Authentication Required'**
  String get loginChallengeTitle;

  /// No description provided for @loginCodeHint.
  ///
  /// In en, this message translates to:
  /// **'000000'**
  String get loginCodeHint;

  /// No description provided for @loginCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Security Code'**
  String get loginCodeLabel;

  /// No description provided for @loginEmailHint.
  ///
  /// In en, this message translates to:
  /// **'name@truereport.local'**
  String get loginEmailHint;

  /// No description provided for @loginEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Corporate Email Address'**
  String get loginEmailLabel;

  /// No description provided for @loginFeatureChecklistDesc.
  ///
  /// In en, this message translates to:
  /// **'Centralized catalog of standardized diagnostic checkpoints with bilingual labels.'**
  String get loginFeatureChecklistDesc;

  /// No description provided for @loginFeatureChecklistTitle.
  ///
  /// In en, this message translates to:
  /// **'Checklist Library'**
  String get loginFeatureChecklistTitle;

  /// No description provided for @loginFeatureLedgerDesc.
  ///
  /// In en, this message translates to:
  /// **'SOC-2 compliant chronological audit events logging all platform mutations and credential resets.'**
  String get loginFeatureLedgerDesc;

  /// No description provided for @loginFeatureLedgerTitle.
  ///
  /// In en, this message translates to:
  /// **'Immutable Security Ledger'**
  String get loginFeatureLedgerTitle;

  /// No description provided for @loginFeatureWorkshopsDesc.
  ///
  /// In en, this message translates to:
  /// **'Workshop onboarding, staff accounts, and template assignment.'**
  String get loginFeatureWorkshopsDesc;

  /// No description provided for @loginFeatureWorkshopsTitle.
  ///
  /// In en, this message translates to:
  /// **'Workshop Management'**
  String get loginFeatureWorkshopsTitle;

  /// No description provided for @loginFooter.
  ///
  /// In en, this message translates to:
  /// **'256-bit TLS Encrypted · SOC-2 Certified'**
  String get loginFooter;

  /// No description provided for @loginLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get loginLanguageLabel;

  /// No description provided for @loginNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'Need help?'**
  String get loginNeedHelp;

  /// No description provided for @loginPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get loginPasswordHint;

  /// No description provided for @loginPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPasswordLabel;

  /// No description provided for @loginPortalBadge.
  ///
  /// In en, this message translates to:
  /// **'PLATFORM ADMINISTRATION'**
  String get loginPortalBadge;

  /// No description provided for @loginPortalTitle.
  ///
  /// In en, this message translates to:
  /// **'Platform Admin Gateway'**
  String get loginPortalTitle;

  /// No description provided for @loginRememberTerminal.
  ///
  /// In en, this message translates to:
  /// **'Remember terminal'**
  String get loginRememberTerminal;

  /// No description provided for @loginShowcaseEyebrow.
  ///
  /// In en, this message translates to:
  /// **'MULTI-TENANT GOVERNANCE'**
  String get loginShowcaseEyebrow;

  /// No description provided for @loginShowcaseHeadline.
  ///
  /// In en, this message translates to:
  /// **'Global Automotive Diagnostic Network Administration'**
  String get loginShowcaseHeadline;

  /// No description provided for @loginShowcaseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Central command hub for multi-tenant workshop networks, master checkpoint libraries, standardized data catalogues, and regulatory audit archives.'**
  String get loginShowcaseSubtitle;

  /// No description provided for @loginSignInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign In to Portal'**
  String get loginSignInButton;

  /// No description provided for @loginSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your corporate credentials to access Platform Admin Gateway.'**
  String get loginSignInSubtitle;

  /// No description provided for @loginSignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Portal'**
  String get loginSignInTitle;

  /// No description provided for @loginStatusDetails.
  ///
  /// In en, this message translates to:
  /// **'·  Latency 14ms  ·  TLS 1.3'**
  String get loginStatusDetails;

  /// No description provided for @loginStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'GRID V4.2 ACTIVE'**
  String get loginStatusLabel;

  /// No description provided for @loginStatusSecured.
  ///
  /// In en, this message translates to:
  /// **'SECURED'**
  String get loginStatusSecured;

  /// No description provided for @loginVerifyButton.
  ///
  /// In en, this message translates to:
  /// **'Verify Security Code'**
  String get loginVerifyButton;

  /// No description provided for @manualTranslationsButtonOpen.
  ///
  /// In en, this message translates to:
  /// **'Add translations manually'**
  String get manualTranslationsButtonOpen;

  /// No description provided for @manualTranslationsEmptyMissing.
  ///
  /// In en, this message translates to:
  /// **'Nothing missing for this language'**
  String get manualTranslationsEmptyMissing;

  /// No description provided for @manualTranslationsEmptyMissingBody.
  ///
  /// In en, this message translates to:
  /// **'Every canonical field already has a translation. Switch to All to review or edit them.'**
  String get manualTranslationsEmptyMissingBody;

  /// No description provided for @manualTranslationsEmptyNone.
  ///
  /// In en, this message translates to:
  /// **'No canonical fields match this filter'**
  String get manualTranslationsEmptyNone;

  /// No description provided for @manualTranslationsEntity.
  ///
  /// In en, this message translates to:
  /// **'Entity'**
  String get manualTranslationsEntity;

  /// No description provided for @manualTranslationsEntityType.
  ///
  /// In en, this message translates to:
  /// **'Entity type'**
  String get manualTranslationsEntityType;

  /// No description provided for @manualTranslationsField.
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get manualTranslationsField;

  /// No description provided for @manualTranslationsFieldProgress.
  ///
  /// In en, this message translates to:
  /// **'Translated'**
  String get manualTranslationsFieldProgress;

  /// No description provided for @manualTranslationsFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get manualTranslationsFilterAll;

  /// No description provided for @manualTranslationsFilterMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get manualTranslationsFilterMissing;

  /// Source JSON key "manualTranslations.groupCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} fields'**
  String manualTranslationsGroupCount(String count);

  /// No description provided for @manualTranslationsHintMissing.
  ///
  /// In en, this message translates to:
  /// **'Not translated yet'**
  String get manualTranslationsHintMissing;

  /// Source JSON key "manualTranslations.pageInfo" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {pages} · {total} fields'**
  String manualTranslationsPageInfo(String page, String pages, String total);

  /// No description provided for @manualTranslationsSafetyCritical.
  ///
  /// In en, this message translates to:
  /// **'Safety critical'**
  String get manualTranslationsSafetyCritical;

  /// No description provided for @manualTranslationsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search source or translation'**
  String get manualTranslationsSearch;

  /// No description provided for @manualTranslationsSource.
  ///
  /// In en, this message translates to:
  /// **'English source'**
  String get manualTranslationsSource;

  /// No description provided for @manualTranslationsStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get manualTranslationsStatusDraft;

  /// No description provided for @manualTranslationsStatusPendingReview.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get manualTranslationsStatusPendingReview;

  /// No description provided for @manualTranslationsStatusReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get manualTranslationsStatusReviewed;

  /// No description provided for @manualTranslationsStatusStale.
  ///
  /// In en, this message translates to:
  /// **'Stale'**
  String get manualTranslationsStatusStale;

  /// No description provided for @manualTranslationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every canonical field in this language, with the English source. Type a translation and save; entries are stored as authored or reviewed, never machine translated.'**
  String get manualTranslationsSubtitle;

  /// No description provided for @manualTranslationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Manual translations'**
  String get manualTranslationsTitle;

  /// No description provided for @manualTranslationsToastSaved.
  ///
  /// In en, this message translates to:
  /// **'Translation saved.'**
  String get manualTranslationsToastSaved;

  /// No description provided for @manualTranslationsTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get manualTranslationsTranslation;

  /// Source JSON key "membersAdminsMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} admins'**
  String membersAdminsMany(String count);

  /// Source JSON key "membersAdminsOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} admin'**
  String membersAdminsOne(String count);

  /// Source JSON key "membersPendingMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} pending'**
  String membersPendingMany(String count);

  /// Source JSON key "membersPendingOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} pending'**
  String membersPendingOne(String count);

  /// Source JSON key "membersTechniciansMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} technicians'**
  String membersTechniciansMany(String count);

  /// Source JSON key "membersTechniciansOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} technician'**
  String membersTechniciansOne(String count);

  /// No description provided for @navChecklist.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get navChecklist;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// No description provided for @navWorkshops.
  ///
  /// In en, this message translates to:
  /// **'Workshops'**
  String get navWorkshops;

  /// No description provided for @optionSetsBackendDefinedBadge.
  ///
  /// In en, this message translates to:
  /// **'Backend-defined'**
  String get optionSetsBackendDefinedBadge;

  /// No description provided for @optionSetsBackendDefinedHelper.
  ///
  /// In en, this message translates to:
  /// **'Codes are fixed by the backend. You can edit labels and order.'**
  String get optionSetsBackendDefinedHelper;

  /// No description provided for @optionSetsChecklistHelper.
  ///
  /// In en, this message translates to:
  /// **'Choices technicians pick when reporting an issue. Add, edit, reorder or retire values.'**
  String get optionSetsChecklistHelper;

  /// No description provided for @optionSetsCodeImmutable.
  ///
  /// In en, this message translates to:
  /// **'Codes cannot be changed after creation.'**
  String get optionSetsCodeImmutable;

  /// No description provided for @optionSetsEmptyChecklist.
  ///
  /// In en, this message translates to:
  /// **'No checklist option sets are configured yet.'**
  String get optionSetsEmptyChecklist;

  /// No description provided for @optionSetsEmptyEnums.
  ///
  /// In en, this message translates to:
  /// **'No enum sets are served yet.'**
  String get optionSetsEmptyEnums;

  /// No description provided for @optionSetsEmptyStatuses.
  ///
  /// In en, this message translates to:
  /// **'No status sets are served yet.'**
  String get optionSetsEmptyStatuses;

  /// No description provided for @optionSetsEnumsHelper.
  ///
  /// In en, this message translates to:
  /// **'Enumerations used by roles, results and measurements. Codes are fixed; labels and order stay editable.'**
  String get optionSetsEnumsHelper;

  /// No description provided for @optionSetsLabelManaged.
  ///
  /// In en, this message translates to:
  /// **'Label is managed by the language catalog.'**
  String get optionSetsLabelManaged;

  /// No description provided for @optionSetsListChecklist.
  ///
  /// In en, this message translates to:
  /// **'Checklist sets'**
  String get optionSetsListChecklist;

  /// No description provided for @optionSetsListEnums.
  ///
  /// In en, this message translates to:
  /// **'Enum sets'**
  String get optionSetsListEnums;

  /// No description provided for @optionSetsListStatuses.
  ///
  /// In en, this message translates to:
  /// **'Status sets'**
  String get optionSetsListStatuses;

  /// No description provided for @optionSetsStatusesHelper.
  ///
  /// In en, this message translates to:
  /// **'Lifecycle status codes shared by every client. Codes are fixed; labels and order stay editable.'**
  String get optionSetsStatusesHelper;

  /// No description provided for @optionSetsTransitionsAction.
  ///
  /// In en, this message translates to:
  /// **'Transitions'**
  String get optionSetsTransitionsAction;

  /// No description provided for @pageAuditEyebrow.
  ///
  /// In en, this message translates to:
  /// **'TAMPER-PROOF LEDGER'**
  String get pageAuditEyebrow;

  /// No description provided for @pageAuditSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Administrative operations and permission changes served by the platform API.'**
  String get pageAuditSubtitle;

  /// No description provided for @pageAuditTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit log'**
  String get pageAuditTitle;

  /// No description provided for @pageChecklistHelper.
  ///
  /// In en, this message translates to:
  /// **'The Checklist is the reusable master catalog for categories, items, and option sets. Workshop Admin builds and publishes inspection templates.'**
  String get pageChecklistHelper;

  /// Source JSON key "page.checklist.items.resultCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String pageChecklistItemsResultCount(String count);

  /// No description provided for @pageChecklistItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Checklist items'**
  String get pageChecklistItemsTitle;

  /// No description provided for @pageChecklistTitle.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get pageChecklistTitle;

  /// No description provided for @pageDashboardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Platform overview and recent activity'**
  String get pageDashboardSubtitle;

  /// No description provided for @pageDashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get pageDashboardTitle;

  /// No description provided for @pageDocumentTypesTitle.
  ///
  /// In en, this message translates to:
  /// **'Report document types'**
  String get pageDocumentTypesTitle;

  /// No description provided for @pageHealthTitle.
  ///
  /// In en, this message translates to:
  /// **'Configuration health'**
  String get pageHealthTitle;

  /// No description provided for @pageIssueOptionsHelper.
  ///
  /// In en, this message translates to:
  /// **'Option sets define the choices technicians pick when reporting an issue. Values are shared across items.'**
  String get pageIssueOptionsHelper;

  /// No description provided for @pageIssueOptionsInlineHint.
  ///
  /// In en, this message translates to:
  /// **'Edit inline; changes save immediately.'**
  String get pageIssueOptionsInlineHint;

  /// No description provided for @pageItemCreateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only the essentials. Evidence and rules are added after the item exists.'**
  String get pageItemCreateSubtitle;

  /// No description provided for @pageItemCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'New checklist item'**
  String get pageItemCreateTitle;

  /// No description provided for @pageItemEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Item editor'**
  String get pageItemEditorTitle;

  /// No description provided for @pageLanguagesAppCommon.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get pageLanguagesAppCommon;

  /// No description provided for @pageLanguagesAppPlatformAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin console'**
  String get pageLanguagesAppPlatformAdmin;

  /// No description provided for @pageLanguagesAppTechnician.
  ///
  /// In en, this message translates to:
  /// **'Technician app'**
  String get pageLanguagesAppTechnician;

  /// No description provided for @pageLanguagesAppWorkshopAdmin.
  ///
  /// In en, this message translates to:
  /// **'Workshop admin'**
  String get pageLanguagesAppWorkshopAdmin;

  /// Source JSON key "page.languages.apps.count" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{translated} of {total}'**
  String pageLanguagesAppsCount(String translated, String total);

  /// No description provided for @pageLanguagesAppsNoCatalog.
  ///
  /// In en, this message translates to:
  /// **'No catalog yet — this app falls back to English'**
  String get pageLanguagesAppsNoCatalog;

  /// No description provided for @pageLanguagesAppsOpen.
  ///
  /// In en, this message translates to:
  /// **'App coverage'**
  String get pageLanguagesAppsOpen;

  /// No description provided for @pageLanguagesAppsTitle.
  ///
  /// In en, this message translates to:
  /// **'Interface text by app'**
  String get pageLanguagesAppsTitle;

  /// No description provided for @pageLanguagesCardContent.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get pageLanguagesCardContent;

  /// Source JSON key "page.languages.card.count" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{translated} of {total}'**
  String pageLanguagesCardCount(String translated, String total);

  /// Source JSON key "page.languages.card.countOnly" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{translated} translated'**
  String pageLanguagesCardCountOnly(String translated);

  /// No description provided for @pageLanguagesCardInterfaceText.
  ///
  /// In en, this message translates to:
  /// **'Interface text'**
  String get pageLanguagesCardInterfaceText;

  /// Source JSON key "page.languages.card.missingCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} missing'**
  String pageLanguagesCardMissingCount(String count);

  /// Source JSON key "page.languages.card.missingInline" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} to translate'**
  String pageLanguagesCardMissingInline(String count);

  /// No description provided for @pageLanguagesCardToTranslate.
  ///
  /// In en, this message translates to:
  /// **'to translate'**
  String get pageLanguagesCardToTranslate;

  /// No description provided for @pageLanguagesCardTranslated.
  ///
  /// In en, this message translates to:
  /// **'Translated'**
  String get pageLanguagesCardTranslated;

  /// No description provided for @pageLanguagesCoverage.
  ///
  /// In en, this message translates to:
  /// **'Translation coverage'**
  String get pageLanguagesCoverage;

  /// No description provided for @pageLanguagesDefaultLanguage.
  ///
  /// In en, this message translates to:
  /// **'Default language'**
  String get pageLanguagesDefaultLanguage;

  /// No description provided for @pageLanguagesMissingTranslations.
  ///
  /// In en, this message translates to:
  /// **'Missing translations'**
  String get pageLanguagesMissingTranslations;

  /// No description provided for @pageLanguagesSourceDefault.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get pageLanguagesSourceDefault;

  /// No description provided for @pageLanguagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Language registry'**
  String get pageLanguagesTitle;

  /// No description provided for @pageMasterLibraryHeading.
  ///
  /// In en, this message translates to:
  /// **'Global Master Library'**
  String get pageMasterLibraryHeading;

  /// No description provided for @pageProfileAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get pageProfileAccount;

  /// No description provided for @pageProfileAdministration.
  ///
  /// In en, this message translates to:
  /// **'Administration'**
  String get pageProfileAdministration;

  /// No description provided for @pageProfileAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get pageProfileAdvanced;

  /// No description provided for @pageProfileChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get pageProfileChangePassword;

  /// No description provided for @pageProfileDirectionLtr.
  ///
  /// In en, this message translates to:
  /// **'Left to right'**
  String get pageProfileDirectionLtr;

  /// No description provided for @pageProfileDirectionRtl.
  ///
  /// In en, this message translates to:
  /// **'Right to left'**
  String get pageProfileDirectionRtl;

  /// No description provided for @pageProfileFieldDirection.
  ///
  /// In en, this message translates to:
  /// **'Text direction'**
  String get pageProfileFieldDirection;

  /// No description provided for @pageProfileFieldEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get pageProfileFieldEmail;

  /// No description provided for @pageProfileFieldLanguage.
  ///
  /// In en, this message translates to:
  /// **'Interface language'**
  String get pageProfileFieldLanguage;

  /// No description provided for @pageProfileFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get pageProfileFieldName;

  /// No description provided for @pageProfileFieldPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get pageProfileFieldPassword;

  /// No description provided for @pageProfileFieldRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get pageProfileFieldRole;

  /// No description provided for @pageProfileHeading.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get pageProfileHeading;

  /// Source JSON key "page.profile.health.issue" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} issue'**
  String pageProfileHealthIssue(String count);

  /// Source JSON key "page.profile.health.issues" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} issues'**
  String pageProfileHealthIssues(String count);

  /// No description provided for @pageProfileLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get pageProfileLanguageTitle;

  /// No description provided for @pageProfilePasswordConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get pageProfilePasswordConfirm;

  /// No description provided for @pageProfilePasswordCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get pageProfilePasswordCurrent;

  /// No description provided for @pageProfilePasswordCurrentInvalid.
  ///
  /// In en, this message translates to:
  /// **'The current password is not correct.'**
  String get pageProfilePasswordCurrentInvalid;

  /// No description provided for @pageProfilePasswordFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not change the password.'**
  String get pageProfilePasswordFailed;

  /// No description provided for @pageProfilePasswordMasked.
  ///
  /// In en, this message translates to:
  /// **'••••••••'**
  String get pageProfilePasswordMasked;

  /// No description provided for @pageProfilePasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get pageProfilePasswordMismatch;

  /// No description provided for @pageProfilePasswordNew.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get pageProfilePasswordNew;

  /// No description provided for @pageProfilePasswordPolicy.
  ///
  /// In en, this message translates to:
  /// **'Needs 12+ characters with upper case, lower case, a number and a symbol.'**
  String get pageProfilePasswordPolicy;

  /// No description provided for @pageProfilePasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Required.'**
  String get pageProfilePasswordRequired;

  /// No description provided for @pageProfilePasswordRule.
  ///
  /// In en, this message translates to:
  /// **'12+ characters with upper case, lower case, a number and a symbol.'**
  String get pageProfilePasswordRule;

  /// No description provided for @pageProfilePasswordSubmit.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get pageProfilePasswordSubmit;

  /// No description provided for @pageProfilePasswordSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password changed.'**
  String get pageProfilePasswordSuccess;

  /// No description provided for @pageProfilePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get pageProfilePasswordTitle;

  /// No description provided for @pageProfilePasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 12 characters.'**
  String get pageProfilePasswordTooShort;

  /// No description provided for @pageProfilePasswordUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Choose a password you have not used before.'**
  String get pageProfilePasswordUnchanged;

  /// No description provided for @pageProfilePlatformAdmins.
  ///
  /// In en, this message translates to:
  /// **'Platform admins'**
  String get pageProfilePlatformAdmins;

  /// No description provided for @pageProfilePreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get pageProfilePreferences;

  /// No description provided for @pageProfileSeedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Load seed data'**
  String get pageProfileSeedConfirm;

  /// No description provided for @pageProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Account, languages, audit, and configuration health.'**
  String get pageProfileSubtitle;

  /// No description provided for @pageProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get pageProfileTitle;

  /// No description provided for @pageReleasesTitle.
  ///
  /// In en, this message translates to:
  /// **'Config releases'**
  String get pageReleasesTitle;

  /// No description provided for @pageReportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get pageReportsTitle;

  /// No description provided for @pageSettingsHeading.
  ///
  /// In en, this message translates to:
  /// **'Platform Settings'**
  String get pageSettingsHeading;

  /// No description provided for @pageSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Languages, audit, and configuration health.'**
  String get pageSettingsSubtitle;

  /// No description provided for @pageSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get pageSettingsTitle;

  /// No description provided for @pageTemplateBuilderTitle.
  ///
  /// In en, this message translates to:
  /// **'Template builder'**
  String get pageTemplateBuilderTitle;

  /// Source JSON key "page.template.progress.categories" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} categories'**
  String pageTemplateProgressCategories(String count);

  /// Source JSON key "page.template.progress.items" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String pageTemplateProgressItems(String count);

  /// No description provided for @pageTemplatesCreate.
  ///
  /// In en, this message translates to:
  /// **'Create template'**
  String get pageTemplatesCreate;

  /// No description provided for @pageTemplatesHelper.
  ///
  /// In en, this message translates to:
  /// **'A template is a reusable set of categories and items from the Checklist. Workshop Admin selects it when creating a job.'**
  String get pageTemplatesHelper;

  /// No description provided for @pageTemplatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Global templates'**
  String get pageTemplatesTitle;

  /// Source JSON key "page.templates.updatedOn" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String pageTemplatesUpdatedOn(String date);

  /// No description provided for @pageTranslationQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation queue'**
  String get pageTranslationQueueTitle;

  /// No description provided for @pageTranslationReviewActionApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get pageTranslationReviewActionApprove;

  /// No description provided for @pageTranslationReviewActionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get pageTranslationReviewActionEdit;

  /// No description provided for @pageTranslationReviewActionReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get pageTranslationReviewActionReject;

  /// Source JSON key "page.translationReview.approveSelected" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Approve selected ({count})'**
  String pageTranslationReviewApproveSelected(String count);

  /// Source JSON key "page.translationReview.approveSelectedBody" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'You selected {count} translations for {language}. Safety-critical fields are included because you selected them explicitly.'**
  String pageTranslationReviewApproveSelectedBody(String count, String language);

  /// Source JSON key "page.translationReview.approveSelectedBodyUi" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Approve {count} selected interface strings for {language}?'**
  String pageTranslationReviewApproveSelectedBodyUi(String count, String language);

  /// Source JSON key "page.translationReview.approveSelectedConfirm" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Approve {count}'**
  String pageTranslationReviewApproveSelectedConfirm(String count);

  /// No description provided for @pageTranslationReviewApproveSelectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve selected translations'**
  String get pageTranslationReviewApproveSelectedTitle;

  /// Source JSON key "page.translationReview.approveSelectedToast" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} translations approved.'**
  String pageTranslationReviewApproveSelectedToast(String count);

  /// No description provided for @pageTranslationReviewBlockedAlreadyApproved.
  ///
  /// In en, this message translates to:
  /// **'Already approved — nothing to generate.'**
  String get pageTranslationReviewBlockedAlreadyApproved;

  /// No description provided for @pageTranslationReviewBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'These safety-critical translations must be reviewed before publishing.'**
  String get pageTranslationReviewBlockedBody;

  /// No description provided for @pageTranslationReviewBlockedGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get pageTranslationReviewBlockedGenerate;

  /// No description provided for @pageTranslationReviewBlockedGeneratedPending.
  ///
  /// In en, this message translates to:
  /// **'Generated — pending review'**
  String get pageTranslationReviewBlockedGeneratedPending;

  /// No description provided for @pageTranslationReviewBlockedOpen.
  ///
  /// In en, this message translates to:
  /// **'Open review queue'**
  String get pageTranslationReviewBlockedOpen;

  /// No description provided for @pageTranslationReviewBlockedProviderDown.
  ///
  /// In en, this message translates to:
  /// **'Translation service unavailable. Try again later, or write the translation manually.'**
  String get pageTranslationReviewBlockedProviderDown;

  /// No description provided for @pageTranslationReviewBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation review required'**
  String get pageTranslationReviewBlockedTitle;

  /// No description provided for @pageTranslationReviewBlockedWrite.
  ///
  /// In en, this message translates to:
  /// **'Write'**
  String get pageTranslationReviewBlockedWrite;

  /// No description provided for @pageTranslationReviewBlockedWriteLabel.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get pageTranslationReviewBlockedWriteLabel;

  /// No description provided for @pageTranslationReviewBlockedWritten.
  ///
  /// In en, this message translates to:
  /// **'Written and approved'**
  String get pageTranslationReviewBlockedWritten;

  /// No description provided for @pageTranslationReviewBulkApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve non-safety'**
  String get pageTranslationReviewBulkApprove;

  /// Source JSON key "page.translationReview.bulkApproveBody" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'This approves {count} pending translations for {language}. Safety-critical instructions and specifications are excluded and stay in the manual queue.'**
  String pageTranslationReviewBulkApproveBody(String count, String language);

  /// Source JSON key "page.translationReview.bulkApproveBodyUi" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'This approves {count} pending interface strings for {language} and writes them to the UI catalogs.'**
  String pageTranslationReviewBulkApproveBodyUi(String count, String language);

  /// Source JSON key "page.translationReview.bulkApproveConfirm" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Approve {count}'**
  String pageTranslationReviewBulkApproveConfirm(String count);

  /// Source JSON key "page.translationReview.bulkApproveCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Approve all {count} pending'**
  String pageTranslationReviewBulkApproveCount(String count);

  /// Source JSON key "page.translationReview.bulkApproveCountUi" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Approve all {count} strings'**
  String pageTranslationReviewBulkApproveCountUi(String count);

  /// Source JSON key "page.translationReview.bulkApproveCountUiWithSkipped" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{eligible} eligible, {skipped} safety-critical skipped'**
  String pageTranslationReviewBulkApproveCountUiWithSkipped(String eligible, String skipped);

  /// Source JSON key "page.translationReview.bulkApproveCountWithSkipped" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{eligible} eligible, {skipped} safety-critical skipped'**
  String pageTranslationReviewBulkApproveCountWithSkipped(String eligible, String skipped);

  /// No description provided for @pageTranslationReviewBulkApproveEmpty.
  ///
  /// In en, this message translates to:
  /// **'There are no pending non-safety translations.'**
  String get pageTranslationReviewBulkApproveEmpty;

  /// No description provided for @pageTranslationReviewBulkApproveTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve non-safety translations'**
  String get pageTranslationReviewBulkApproveTitle;

  /// Source JSON key "page.translationReview.bulkApproveToast" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} translations approved.'**
  String pageTranslationReviewBulkApproveToast(String count);

  /// Source JSON key "page.translationReview.bulkApproveToastUi" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} interface strings approved and written to the catalogs.'**
  String pageTranslationReviewBulkApproveToastUi(String count);

  /// No description provided for @pageTranslationReviewBulkApproveUi.
  ///
  /// In en, this message translates to:
  /// **'Approve all interface text'**
  String get pageTranslationReviewBulkApproveUi;

  /// No description provided for @pageTranslationReviewColumnApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved translation'**
  String get pageTranslationReviewColumnApproved;

  /// No description provided for @pageTranslationReviewColumnEntity.
  ///
  /// In en, this message translates to:
  /// **'Entity'**
  String get pageTranslationReviewColumnEntity;

  /// No description provided for @pageTranslationReviewColumnField.
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get pageTranslationReviewColumnField;

  /// No description provided for @pageTranslationReviewColumnMachine.
  ///
  /// In en, this message translates to:
  /// **'Machine output'**
  String get pageTranslationReviewColumnMachine;

  /// No description provided for @pageTranslationReviewColumnProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get pageTranslationReviewColumnProvider;

  /// No description provided for @pageTranslationReviewColumnSource.
  ///
  /// In en, this message translates to:
  /// **'Source (English)'**
  String get pageTranslationReviewColumnSource;

  /// No description provided for @pageTranslationReviewEditBody.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get pageTranslationReviewEditBody;

  /// No description provided for @pageTranslationReviewEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit translation'**
  String get pageTranslationReviewEditTitle;

  /// No description provided for @pageTranslationReviewEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'No translations match this language and state.'**
  String get pageTranslationReviewEmptyBody;

  /// Source JSON key "page.translationReview.emptyNotTranslatedBody" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} English strings have no {language} translation.'**
  String pageTranslationReviewEmptyNotTranslatedBody(String count, String language);

  /// No description provided for @pageTranslationReviewEmptyNotTranslatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not translated yet'**
  String get pageTranslationReviewEmptyNotTranslatedTitle;

  /// No description provided for @pageTranslationReviewEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this queue'**
  String get pageTranslationReviewEmptyTitle;

  /// No description provided for @pageTranslationReviewFailedEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing failed.'**
  String get pageTranslationReviewFailedEmpty;

  /// No description provided for @pageTranslationReviewFailedErrorNoChange.
  ///
  /// In en, this message translates to:
  /// **'The provider returned the English text'**
  String get pageTranslationReviewFailedErrorNoChange;

  /// No description provided for @pageTranslationReviewFailedErrorOther.
  ///
  /// In en, this message translates to:
  /// **'Translation failed'**
  String get pageTranslationReviewFailedErrorOther;

  /// No description provided for @pageTranslationReviewFailedErrorPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'A placeholder was damaged'**
  String get pageTranslationReviewFailedErrorPlaceholder;

  /// No description provided for @pageTranslationReviewFailedErrorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'The provider was rate limited'**
  String get pageTranslationReviewFailedErrorRateLimited;

  /// No description provided for @pageTranslationReviewFailedErrorTruncated.
  ///
  /// In en, this message translates to:
  /// **'The sentence was cut short'**
  String get pageTranslationReviewFailedErrorTruncated;

  /// Source JSON key "page.translationReview.failedRetried" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} strings requeued'**
  String pageTranslationReviewFailedRetried(String count);

  /// No description provided for @pageTranslationReviewFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry translation'**
  String get pageTranslationReviewFailedRetry;

  /// No description provided for @pageTranslationReviewFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t be translated'**
  String get pageTranslationReviewFailedTitle;

  /// Source JSON key "page.translationReview.failedTitleCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} strings couldn\'t be translated'**
  String pageTranslationReviewFailedTitleCount(String count);

  /// Source JSON key "page.translationReview.failedView" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} couldn\'t be translated'**
  String pageTranslationReviewFailedView(String count);

  /// No description provided for @pageTranslationReviewFilterPending.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get pageTranslationReviewFilterPending;

  /// No description provided for @pageTranslationReviewFilterReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get pageTranslationReviewFilterReviewed;

  /// No description provided for @pageTranslationReviewFilterStale.
  ///
  /// In en, this message translates to:
  /// **'Stale'**
  String get pageTranslationReviewFilterStale;

  /// No description provided for @pageTranslationReviewGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate translations'**
  String get pageTranslationReviewGenerate;

  /// Source JSON key "page.translationReview.generateBody" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Queue machine translations for {language}? {count} fields will be translated in the background.'**
  String pageTranslationReviewGenerateBody(String language, String count);

  /// Source JSON key "page.translationReview.generateBodyUi" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Queue machine translations for {count} interface strings in {language}? Approved values are written to the UI catalogs.'**
  String pageTranslationReviewGenerateBodyUi(String count, String language);

  /// Source JSON key "page.translationReview.generateConfirm" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Generate {count}'**
  String pageTranslationReviewGenerateConfirm(String count);

  /// Source JSON key "page.translationReview.generateCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Generate {count}'**
  String pageTranslationReviewGenerateCount(String count);

  /// No description provided for @pageTranslationReviewGenerateEmpty.
  ///
  /// In en, this message translates to:
  /// **'There is nothing to translate for this language.'**
  String get pageTranslationReviewGenerateEmpty;

  /// No description provided for @pageTranslationReviewGenerateTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate translations'**
  String get pageTranslationReviewGenerateTitle;

  /// No description provided for @pageTranslationReviewGenerateTitleUi.
  ///
  /// In en, this message translates to:
  /// **'Generate interface text'**
  String get pageTranslationReviewGenerateTitleUi;

  /// Source JSON key "page.translationReview.generateToast" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} translations queued. They will appear here when the worker finishes.'**
  String pageTranslationReviewGenerateToast(String count);

  /// Source JSON key "page.translationReview.generateToastUi" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} interface strings queued. Approve them here to write the UI catalogs.'**
  String pageTranslationReviewGenerateToastUi(String count);

  /// No description provided for @pageTranslationReviewGenerateUi.
  ///
  /// In en, this message translates to:
  /// **'Generate interface text'**
  String get pageTranslationReviewGenerateUi;

  /// No description provided for @pageTranslationReviewIssueEntity.
  ///
  /// In en, this message translates to:
  /// **'Entity'**
  String get pageTranslationReviewIssueEntity;

  /// No description provided for @pageTranslationReviewIssueField.
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get pageTranslationReviewIssueField;

  /// No description provided for @pageTranslationReviewIssueLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get pageTranslationReviewIssueLanguage;

  /// Source JSON key "page.translationReview.issue.more" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'and {count} more'**
  String pageTranslationReviewIssueMore(String count);

  /// No description provided for @pageTranslationReviewIssueReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get pageTranslationReviewIssueReason;

  /// No description provided for @pageTranslationReviewLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get pageTranslationReviewLanguage;

  /// Source JSON key "page.translationReview.pageRange" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{start}–{end} of {total}'**
  String pageTranslationReviewPageRange(String start, String end, String total);

  /// Source JSON key "page.translationReview.position" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{index} of {total} on this page · {scopeTotal} to review'**
  String pageTranslationReviewPosition(String index, String total, String scopeTotal);

  /// Source JSON key "page.translationReview.progressCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} strings'**
  String pageTranslationReviewProgressCount(String done, String total);

  /// Source JSON key "page.translationReview.progressFailed" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String pageTranslationReviewProgressFailed(String count);

  /// No description provided for @pageTranslationReviewProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Translating in the background'**
  String get pageTranslationReviewProgressTitle;

  /// No description provided for @pageTranslationReviewRejectNote.
  ///
  /// In en, this message translates to:
  /// **'Why is this translation rejected?'**
  String get pageTranslationReviewRejectNote;

  /// No description provided for @pageTranslationReviewRejectTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject translation'**
  String get pageTranslationReviewRejectTitle;

  /// No description provided for @pageTranslationReviewSafetyBadge.
  ///
  /// In en, this message translates to:
  /// **'Safety critical'**
  String get pageTranslationReviewSafetyBadge;

  /// No description provided for @pageTranslationReviewScopeContent.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get pageTranslationReviewScopeContent;

  /// No description provided for @pageTranslationReviewScopeHelp.
  ///
  /// In en, this message translates to:
  /// **'Content covers categories, items and templates. Interface text covers menus, buttons and messages.'**
  String get pageTranslationReviewScopeHelp;

  /// No description provided for @pageTranslationReviewScopeInterfaceText.
  ///
  /// In en, this message translates to:
  /// **'Interface text'**
  String get pageTranslationReviewScopeInterfaceText;

  /// No description provided for @pageTranslationReviewSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get pageTranslationReviewSelectAll;

  /// No description provided for @pageTranslationReviewState.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get pageTranslationReviewState;

  /// No description provided for @pageTranslationReviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Approve, edit or reject machine translations before they can be published.'**
  String get pageTranslationReviewSubtitle;

  /// Source JSON key "page.translationReview.summaryCoverage" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{language} · {translated} of {total} translated · {pending} pending'**
  String pageTranslationReviewSummaryCoverage(String language, String translated, String total, String pending);

  /// No description provided for @pageTranslationReviewSummaryPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pageTranslationReviewSummaryPending;

  /// No description provided for @pageTranslationReviewSummaryReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get pageTranslationReviewSummaryReviewed;

  /// No description provided for @pageTranslationReviewSummarySafetyBlocked.
  ///
  /// In en, this message translates to:
  /// **'Safety-critical blocked'**
  String get pageTranslationReviewSummarySafetyBlocked;

  /// No description provided for @pageTranslationReviewSummarySafetyPending.
  ///
  /// In en, this message translates to:
  /// **'Safety-critical pending'**
  String get pageTranslationReviewSummarySafetyPending;

  /// No description provided for @pageTranslationReviewSummaryStale.
  ///
  /// In en, this message translates to:
  /// **'Stale'**
  String get pageTranslationReviewSummaryStale;

  /// No description provided for @pageTranslationReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Content review'**
  String get pageTranslationReviewTitle;

  /// No description provided for @pageTranslationReviewToastApproved.
  ///
  /// In en, this message translates to:
  /// **'Translation approved'**
  String get pageTranslationReviewToastApproved;

  /// No description provided for @pageTranslationReviewToastRejected.
  ///
  /// In en, this message translates to:
  /// **'Translation rejected'**
  String get pageTranslationReviewToastRejected;

  /// No description provided for @pageTranslationReviewToastSaved.
  ///
  /// In en, this message translates to:
  /// **'Translation saved'**
  String get pageTranslationReviewToastSaved;

  /// No description provided for @pageUiMessagesReviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review machine translations, fix changed keys, and approve the file before publishing.'**
  String get pageUiMessagesReviewSubtitle;

  /// No description provided for @pageUiMessagesReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review UI messages'**
  String get pageUiMessagesReviewTitle;

  /// No description provided for @pageWorkshopTemplatesHelper.
  ///
  /// In en, this message translates to:
  /// **'Published templates created by Workshop Admin and available for this workshop.'**
  String get pageWorkshopTemplatesHelper;

  /// No description provided for @pageWorkshopsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add workshop'**
  String get pageWorkshopsAdd;

  /// No description provided for @pageWorkshopsEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit workshop'**
  String get pageWorkshopsEdit;

  /// No description provided for @pageWorkshopsRegister.
  ///
  /// In en, this message translates to:
  /// **'Register Workshop'**
  String get pageWorkshopsRegister;

  /// Source JSON key "page.workshops.resultCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} workshops'**
  String pageWorkshopsResultCount(String count);

  /// No description provided for @pageWorkshopsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage workshops, staff, and their templates'**
  String get pageWorkshopsSubtitle;

  /// No description provided for @paginationOf.
  ///
  /// In en, this message translates to:
  /// **'of'**
  String get paginationOf;

  /// Source JSON key "pagination.pageInfo" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {pages} · {total} events'**
  String paginationPageInfo(String page, String pages, String total);

  /// Source JSON key "platformAdmins.disableBody" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Disable {name}? They will be signed out and can no longer sign in.'**
  String platformAdminsDisableBody(String name);

  /// No description provided for @platformAdminsDisableTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable platform admin'**
  String get platformAdminsDisableTitle;

  /// No description provided for @platformAdminsDisabledToast.
  ///
  /// In en, this message translates to:
  /// **'Platform admin disabled.'**
  String get platformAdminsDisabledToast;

  /// No description provided for @platformAdminsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Invite a second admin so template approvals can use four eyes.'**
  String get platformAdminsEmptyBody;

  /// No description provided for @platformAdminsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No platform admins yet'**
  String get platformAdminsEmptyTitle;

  /// No description provided for @platformAdminsHelper.
  ///
  /// In en, this message translates to:
  /// **'They sign in with this temporary password and can change it later in Profile.'**
  String get platformAdminsHelper;

  /// No description provided for @platformAdminsInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite admin'**
  String get platformAdminsInvite;

  /// No description provided for @platformAdminsInviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite platform admin'**
  String get platformAdminsInviteTitle;

  /// No description provided for @platformAdminsInvitedToast.
  ///
  /// In en, this message translates to:
  /// **'Platform admin invited.'**
  String get platformAdminsInvitedToast;

  /// No description provided for @platformAdminsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'People who can approve platform changes.'**
  String get platformAdminsSubtitle;

  /// No description provided for @platformAdminsTitle.
  ///
  /// In en, this message translates to:
  /// **'Platform admins'**
  String get platformAdminsTitle;

  /// No description provided for @pluralCategoriesOne.
  ///
  /// In en, this message translates to:
  /// **'1 category'**
  String get pluralCategoriesOne;

  /// Source JSON key "plural.categories.other" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} categories'**
  String pluralCategoriesOther(String count);

  /// No description provided for @pluralCategoriesTwo.
  ///
  /// In en, this message translates to:
  /// **'2 categories'**
  String get pluralCategoriesTwo;

  /// No description provided for @pluralCategoriesZero.
  ///
  /// In en, this message translates to:
  /// **'0 categories'**
  String get pluralCategoriesZero;

  /// No description provided for @pluralItemsOne.
  ///
  /// In en, this message translates to:
  /// **'1 item'**
  String get pluralItemsOne;

  /// Source JSON key "plural.items.other" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String pluralItemsOther(String count);

  /// No description provided for @pluralItemsTwo.
  ///
  /// In en, this message translates to:
  /// **'2 items'**
  String get pluralItemsTwo;

  /// No description provided for @pluralItemsZero.
  ///
  /// In en, this message translates to:
  /// **'0 items'**
  String get pluralItemsZero;

  /// No description provided for @previewItemEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your checklist line appears here.'**
  String get previewItemEmpty;

  /// No description provided for @previewItemNoEvidence.
  ///
  /// In en, this message translates to:
  /// **'No photo evidence required.'**
  String get previewItemNoEvidence;

  /// No description provided for @profileSignOutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You will be signed out of Platform Admin on this device.'**
  String get profileSignOutConfirmBody;

  /// No description provided for @queueApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get queueApproved;

  /// No description provided for @queueClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get queueClearSelection;

  /// No description provided for @queueDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get queueDraft;

  /// No description provided for @queueMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get queueMissing;

  /// No description provided for @queueReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get queueReviewed;

  /// Source JSON key "queue.selectedCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String queueSelectedCount(String count);

  /// No description provided for @queueTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get queueTotal;

  /// No description provided for @referenceCodeHelper.
  ///
  /// In en, this message translates to:
  /// **'Letters, numbers, dot, dash or underscore. It cannot be changed later.'**
  String get referenceCodeHelper;

  /// No description provided for @referenceCodeHint.
  ///
  /// In en, this message translates to:
  /// **'UPPER_SNAKE_CASE'**
  String get referenceCodeHint;

  /// Source JSON key "reference.confirmRetireBody" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Retiring hides {code} from clients. This cannot be undone.'**
  String referenceConfirmRetireBody(String code);

  /// No description provided for @referenceConfirmRetireTitle.
  ///
  /// In en, this message translates to:
  /// **'Retire record'**
  String get referenceConfirmRetireTitle;

  /// No description provided for @referenceCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get referenceCreate;

  /// No description provided for @referenceCreateEnumTitle.
  ///
  /// In en, this message translates to:
  /// **'Create enum value'**
  String get referenceCreateEnumTitle;

  /// No description provided for @referenceCreateStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Create status'**
  String get referenceCreateStatusTitle;

  /// No description provided for @referenceDraftBadge.
  ///
  /// In en, this message translates to:
  /// **'Draft — not visible to clients'**
  String get referenceDraftBadge;

  /// Source JSON key "reference.draftGroupTitle" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Drafts ({count}) · hidden from clients'**
  String referenceDraftGroupTitle(String count);

  /// No description provided for @referenceEditEnumTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit enum value'**
  String get referenceEditEnumTitle;

  /// No description provided for @referenceEditStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit status'**
  String get referenceEditStatusTitle;

  /// No description provided for @referenceEntityLabel.
  ///
  /// In en, this message translates to:
  /// **'Entity'**
  String get referenceEntityLabel;

  /// No description provided for @referenceErrorCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use letters, numbers, dot, dash or underscore, starting with a letter or number.'**
  String get referenceErrorCodeInvalid;

  /// No description provided for @referenceErrorExists.
  ///
  /// In en, this message translates to:
  /// **'That code already exists.'**
  String get referenceErrorExists;

  /// No description provided for @referenceErrorForbidden.
  ///
  /// In en, this message translates to:
  /// **'Only Platform Admin can change reference data.'**
  String get referenceErrorForbidden;

  /// No description provided for @referenceErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'The reference change failed.'**
  String get referenceErrorGeneric;

  /// No description provided for @referenceErrorLabelKeyFormat.
  ///
  /// In en, this message translates to:
  /// **'Use a catalog key without spaces.'**
  String get referenceErrorLabelKeyFormat;

  /// No description provided for @referenceErrorLabelKeyUnknown.
  ///
  /// In en, this message translates to:
  /// **'That label key is not present in the UI catalogs.'**
  String get referenceErrorLabelKeyUnknown;

  /// No description provided for @referenceErrorOrderInvalid.
  ///
  /// In en, this message translates to:
  /// **'Order must be zero or more.'**
  String get referenceErrorOrderInvalid;

  /// No description provided for @referenceErrorStateInvalid.
  ///
  /// In en, this message translates to:
  /// **'Only drafts can be published, and only published records can be retired.'**
  String get referenceErrorStateInvalid;

  /// No description provided for @referenceErrorTransitionInvalid.
  ///
  /// In en, this message translates to:
  /// **'Every edge needs a from code, a to code and a role.'**
  String get referenceErrorTransitionInvalid;

  /// No description provided for @referenceImpactClean.
  ///
  /// In en, this message translates to:
  /// **'No items, jobs, templates or documents reference this record.'**
  String get referenceImpactClean;

  /// Source JSON key "reference.impactConfirm" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Retire {code}?'**
  String referenceImpactConfirm(String code);

  /// Source JSON key "reference.impactCounts" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{items} items · {jobs} jobs · {templates} templates · {documents} documents'**
  String referenceImpactCounts(String items, String jobs, String templates, String documents);

  /// No description provided for @referenceImpactLoadError.
  ///
  /// In en, this message translates to:
  /// **'The impact check failed. Nothing was changed.'**
  String get referenceImpactLoadError;

  /// No description provided for @referenceImpactTitle.
  ///
  /// In en, this message translates to:
  /// **'Retire impact'**
  String get referenceImpactTitle;

  /// Source JSON key "reference.inUseBody" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'This record is referenced by {items} items, {jobs} jobs, {templates} templates and {documents} documents, so it stays published.'**
  String referenceInUseBody(String items, String jobs, String templates, String documents);

  /// No description provided for @referenceInUseTitle.
  ///
  /// In en, this message translates to:
  /// **'Still in use'**
  String get referenceInUseTitle;

  /// No description provided for @referenceLabelKeyHelper.
  ///
  /// In en, this message translates to:
  /// **'Must already exist in the common, workshop admin or technician catalogs.'**
  String get referenceLabelKeyHelper;

  /// No description provided for @referenceNotSelectableLabel.
  ///
  /// In en, this message translates to:
  /// **'Not selectable in forms'**
  String get referenceNotSelectableLabel;

  /// Source JSON key "reference.positionLabel" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Position {index} of {total}'**
  String referencePositionLabel(String index, String total);

  /// No description provided for @referencePublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get referencePublish;

  /// No description provided for @referencePublished.
  ///
  /// In en, this message translates to:
  /// **'Published.'**
  String get referencePublished;

  /// No description provided for @referencePublishedBadge.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get referencePublishedBadge;

  /// Source JSON key "reference.publishedGroupTitle" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Published ({count})'**
  String referencePublishedGroupTitle(String count);

  /// Source JSON key "reference.recordSummary" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{total} records · {drafts} draft'**
  String referenceRecordSummary(String total, String drafts);

  /// No description provided for @referenceReordered.
  ///
  /// In en, this message translates to:
  /// **'Order updated.'**
  String get referenceReordered;

  /// No description provided for @referenceRetire.
  ///
  /// In en, this message translates to:
  /// **'Retire'**
  String get referenceRetire;

  /// No description provided for @referenceRetired.
  ///
  /// In en, this message translates to:
  /// **'Retired.'**
  String get referenceRetired;

  /// No description provided for @referenceSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved.'**
  String get referenceSaved;

  /// No description provided for @referenceSelectableHelper.
  ///
  /// In en, this message translates to:
  /// **'Selectable records can be chosen in client forms.'**
  String get referenceSelectableHelper;

  /// No description provided for @referenceToneDanger.
  ///
  /// In en, this message translates to:
  /// **'Danger'**
  String get referenceToneDanger;

  /// No description provided for @referenceToneInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get referenceToneInfo;

  /// No description provided for @referenceToneNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get referenceToneNeutral;

  /// No description provided for @referenceToneSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get referenceToneSuccess;

  /// No description provided for @referenceToneWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get referenceToneWarning;

  /// Source JSON key "reference.valueParentLabel" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'in {parent}'**
  String referenceValueParentLabel(String parent);

  /// Source JSON key "reference.valueSummary" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} values'**
  String referenceValueSummary(String count);

  /// No description provided for @referenceVisibleForHelper.
  ///
  /// In en, this message translates to:
  /// **'Platform Admin always receives the record; choose the other clients.'**
  String get referenceVisibleForHelper;

  /// No description provided for @reportsDialogEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit document type'**
  String get reportsDialogEditTitle;

  /// No description provided for @reportsFormActiveStatusDesc.
  ///
  /// In en, this message translates to:
  /// **'Make this document type available for workshop inspections'**
  String get reportsFormActiveStatusDesc;

  /// No description provided for @reportsFormActiveStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Active status'**
  String get reportsFormActiveStatusLabel;

  /// No description provided for @reportsFormFieldCodeHelper.
  ///
  /// In en, this message translates to:
  /// **'Unique uppercase technical code (e.g. INSPECTION_REPORT)'**
  String get reportsFormFieldCodeHelper;

  /// No description provided for @reportsFormFieldNameHelper.
  ///
  /// In en, this message translates to:
  /// **'Plain English display name for this document type'**
  String get reportsFormFieldNameHelper;

  /// No description provided for @reportsFormOptionalAtPublication.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get reportsFormOptionalAtPublication;

  /// No description provided for @reportsFormOptionalFieldDesc.
  ///
  /// In en, this message translates to:
  /// **'Optional document that can be included during report generation'**
  String get reportsFormOptionalFieldDesc;

  /// No description provided for @reportsFormRequiredAtPublication.
  ///
  /// In en, this message translates to:
  /// **'Required at publication'**
  String get reportsFormRequiredAtPublication;

  /// No description provided for @reportsFormRequiredFieldDesc.
  ///
  /// In en, this message translates to:
  /// **'Mandatory document for workshop report publication'**
  String get reportsFormRequiredFieldDesc;

  /// No description provided for @reportsFormReviewEnglishName.
  ///
  /// In en, this message translates to:
  /// **'English name'**
  String get reportsFormReviewEnglishName;

  /// No description provided for @reportsFormSectionIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get reportsFormSectionIdentity;

  /// No description provided for @reportsFormSectionPublicationRequirement.
  ///
  /// In en, this message translates to:
  /// **'Publication requirement'**
  String get reportsFormSectionPublicationRequirement;

  /// No description provided for @reportsFormSectionReview.
  ///
  /// In en, this message translates to:
  /// **'Review & Save'**
  String get reportsFormSectionReview;

  /// No description provided for @reportsFormSectionSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get reportsFormSectionSettings;

  /// No description provided for @reportsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Report documents available to workshops'**
  String get reportsSubtitle;

  /// No description provided for @resetPasswordHelper.
  ///
  /// In en, this message translates to:
  /// **'Set a new password for this administrator. Every other signed-in device will be signed out.'**
  String get resetPasswordHelper;

  /// No description provided for @resetPasswordSubmit.
  ///
  /// In en, this message translates to:
  /// **'Update password'**
  String get resetPasswordSubmit;

  /// No description provided for @resetPasswordSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password updated. Share it with the workshop administrator.'**
  String get resetPasswordSuccess;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPasswordTitle;

  /// No description provided for @reviewFieldBody.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get reviewFieldBody;

  /// No description provided for @reviewFieldDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get reviewFieldDescription;

  /// No description provided for @reviewFieldInstruction.
  ///
  /// In en, this message translates to:
  /// **'Instruction'**
  String get reviewFieldInstruction;

  /// No description provided for @reviewFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get reviewFieldLabel;

  /// No description provided for @reviewFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get reviewFieldName;

  /// No description provided for @reviewFieldNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get reviewFieldNote;

  /// No description provided for @reviewFieldSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get reviewFieldSummary;

  /// No description provided for @reviewFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get reviewFieldTitle;

  /// No description provided for @sectionDashboardAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get sectionDashboardAlerts;

  /// No description provided for @sectionDashboardKpis.
  ///
  /// In en, this message translates to:
  /// **'Key metrics'**
  String get sectionDashboardKpis;

  /// No description provided for @sectionDashboardQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get sectionDashboardQuickActions;

  /// No description provided for @sectionDashboardRecentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get sectionDashboardRecentActivity;

  /// No description provided for @sectionItemAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get sectionItemAdvanced;

  /// No description provided for @sectionItemBasics.
  ///
  /// In en, this message translates to:
  /// **'Basics'**
  String get sectionItemBasics;

  /// No description provided for @sectionItemCreateContent.
  ///
  /// In en, this message translates to:
  /// **'Checklist text'**
  String get sectionItemCreateContent;

  /// No description provided for @sectionItemCreateContentBody.
  ///
  /// In en, this message translates to:
  /// **'What the technician sees and does.'**
  String get sectionItemCreateContentBody;

  /// No description provided for @sectionItemCreateIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get sectionItemCreateIdentity;

  /// No description provided for @sectionItemCreateNext.
  ///
  /// In en, this message translates to:
  /// **'What happens next'**
  String get sectionItemCreateNext;

  /// No description provided for @sectionItemCreateNextBody.
  ///
  /// In en, this message translates to:
  /// **'The item is created as a draft. Add evidence rules, issue fields and measurement bands from the item page, then publish.'**
  String get sectionItemCreateNextBody;

  /// No description provided for @sectionItemCreateOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional details'**
  String get sectionItemCreateOptional;

  /// No description provided for @sectionItemCreateOptionalBody.
  ///
  /// In en, this message translates to:
  /// **'Measurement unit, tool and behaviour flags.'**
  String get sectionItemCreateOptionalBody;

  /// No description provided for @sectionItemCreatePreview.
  ///
  /// In en, this message translates to:
  /// **'Technician preview'**
  String get sectionItemCreatePreview;

  /// No description provided for @sectionItemCreatePreviewBody.
  ///
  /// In en, this message translates to:
  /// **'How this line appears in the checklist.'**
  String get sectionItemCreatePreviewBody;

  /// No description provided for @sectionItemCreateRequired.
  ///
  /// In en, this message translates to:
  /// **'Required fields.'**
  String get sectionItemCreateRequired;

  /// No description provided for @sectionItemEvidenceRules.
  ///
  /// In en, this message translates to:
  /// **'Evidence rules'**
  String get sectionItemEvidenceRules;

  /// No description provided for @sectionItemGuideImage.
  ///
  /// In en, this message translates to:
  /// **'Guide image'**
  String get sectionItemGuideImage;

  /// No description provided for @sectionItemIssueFields.
  ///
  /// In en, this message translates to:
  /// **'Issue fields'**
  String get sectionItemIssueFields;

  /// No description provided for @sectionItemMeasurementBands.
  ///
  /// In en, this message translates to:
  /// **'Measurement bands'**
  String get sectionItemMeasurementBands;

  /// No description provided for @sectionLanguagesCoverage.
  ///
  /// In en, this message translates to:
  /// **'Languages'**
  String get sectionLanguagesCoverage;

  /// No description provided for @sectionOptionSetValues.
  ///
  /// In en, this message translates to:
  /// **'Values'**
  String get sectionOptionSetValues;

  /// No description provided for @sectionReportsDocuments.
  ///
  /// In en, this message translates to:
  /// **'Report Documents'**
  String get sectionReportsDocuments;

  /// No description provided for @sectionTemplateVersionHistory.
  ///
  /// In en, this message translates to:
  /// **'Version history'**
  String get sectionTemplateVersionHistory;

  /// No description provided for @sectionWorkshopAdministrator.
  ///
  /// In en, this message translates to:
  /// **'Workshop administrator'**
  String get sectionWorkshopAdministrator;

  /// No description provided for @sectionWorkshopAdministratorHelp.
  ///
  /// In en, this message translates to:
  /// **'The first administrator signs in with the contact email above and this temporary password, then can change it in Settings.'**
  String get sectionWorkshopAdministratorHelp;

  /// No description provided for @sectionWorkshopAdmins.
  ///
  /// In en, this message translates to:
  /// **'Workshop Admins'**
  String get sectionWorkshopAdmins;

  /// No description provided for @sectionWorkshopCapacityDesc.
  ///
  /// In en, this message translates to:
  /// **'Configure facility bay count and target workload capacity.'**
  String get sectionWorkshopCapacityDesc;

  /// No description provided for @sectionWorkshopContact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get sectionWorkshopContact;

  /// No description provided for @sectionWorkshopIdentity.
  ///
  /// In en, this message translates to:
  /// **'Facility identity'**
  String get sectionWorkshopIdentity;

  /// No description provided for @sectionWorkshopInitialTemplate.
  ///
  /// In en, this message translates to:
  /// **'Initial inspection template'**
  String get sectionWorkshopInitialTemplate;

  /// No description provided for @sectionWorkshopInitialTemplateDesc.
  ///
  /// In en, this message translates to:
  /// **'Select the initial published template to assign to this facility.'**
  String get sectionWorkshopInitialTemplateDesc;

  /// No description provided for @sectionWorkshopPendingInvitations.
  ///
  /// In en, this message translates to:
  /// **'Pending invitations'**
  String get sectionWorkshopPendingInvitations;

  /// No description provided for @sectionWorkshopTechnicians.
  ///
  /// In en, this message translates to:
  /// **'Technicians'**
  String get sectionWorkshopTechnicians;

  /// No description provided for @settingsAuditBody.
  ///
  /// In en, this message translates to:
  /// **'Chronological platform events with actor and reason attribution.'**
  String get settingsAuditBody;

  /// No description provided for @settingsAuditEventOne.
  ///
  /// In en, this message translates to:
  /// **'1 audit event'**
  String get settingsAuditEventOne;

  /// Source JSON key "settings.audit.eventsCount" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} audit events'**
  String settingsAuditEventsCount(String count);

  /// Source JSON key "settings.audit.eventsCountCapped" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count}+ audit events'**
  String settingsAuditEventsCountCapped(String count);

  /// No description provided for @settingsAuditNoEvents.
  ///
  /// In en, this message translates to:
  /// **'No audit events yet.'**
  String get settingsAuditNoEvents;

  /// No description provided for @settingsAuditTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit & Compliance'**
  String get settingsAuditTitle;

  /// No description provided for @settingsHealthBody.
  ///
  /// In en, this message translates to:
  /// **'Live integrity checks across translations, templates, and measurement rules.'**
  String get settingsHealthBody;

  /// No description provided for @settingsMaintenanceBody.
  ///
  /// In en, this message translates to:
  /// **'Load or reset the default checklist seed data. Report history is not affected.'**
  String get settingsMaintenanceBody;

  /// No description provided for @settingsMaintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Developer / Maintenance'**
  String get settingsMaintenanceTitle;

  /// No description provided for @settingsScopeBadge.
  ///
  /// In en, this message translates to:
  /// **'CONFIGURATION SCOPE • GLOBAL ROOT'**
  String get settingsScopeBadge;

  /// No description provided for @settingsTranslationReviewAction.
  ///
  /// In en, this message translates to:
  /// **'Open queue'**
  String get settingsTranslationReviewAction;

  /// No description provided for @settingsTranslationReviewBody.
  ///
  /// In en, this message translates to:
  /// **'Review machine translations waiting to be published.'**
  String get settingsTranslationReviewBody;

  /// No description provided for @settingsTranslationReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Content review'**
  String get settingsTranslationReviewTitle;

  /// No description provided for @shortcutApprove.
  ///
  /// In en, this message translates to:
  /// **'A approve'**
  String get shortcutApprove;

  /// No description provided for @shortcutCtrlK.
  ///
  /// In en, this message translates to:
  /// **'Ctrl K'**
  String get shortcutCtrlK;

  /// No description provided for @shortcutEdit.
  ///
  /// In en, this message translates to:
  /// **'E edit'**
  String get shortcutEdit;

  /// No description provided for @shortcutMove.
  ///
  /// In en, this message translates to:
  /// **'J/K move'**
  String get shortcutMove;

  /// No description provided for @shortcutReject.
  ///
  /// In en, this message translates to:
  /// **'R reject'**
  String get shortcutReject;

  /// No description provided for @sidebarLanguagesActionContinueGeneration.
  ///
  /// In en, this message translates to:
  /// **'Continue generation'**
  String get sidebarLanguagesActionContinueGeneration;

  /// No description provided for @sidebarLanguagesActionGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate translations'**
  String get sidebarLanguagesActionGenerate;

  /// No description provided for @sidebarLanguagesActionGenerateMissing.
  ///
  /// In en, this message translates to:
  /// **'Generate missing translations'**
  String get sidebarLanguagesActionGenerateMissing;

  /// No description provided for @sidebarLanguagesActionPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish language'**
  String get sidebarLanguagesActionPublish;

  /// No description provided for @sidebarLanguagesActionReview.
  ///
  /// In en, this message translates to:
  /// **'Review and approve'**
  String get sidebarLanguagesActionReview;

  /// No description provided for @sidebarLanguagesActionView.
  ///
  /// In en, this message translates to:
  /// **'View language'**
  String get sidebarLanguagesActionView;

  /// No description provided for @sidebarLanguagesAllLive.
  ///
  /// In en, this message translates to:
  /// **'All languages live'**
  String get sidebarLanguagesAllLive;

  /// No description provided for @sidebarLanguagesContinueSetup.
  ///
  /// In en, this message translates to:
  /// **'Continue setup'**
  String get sidebarLanguagesContinueSetup;

  /// Source JSON key "sidebar.languages.generating" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Generating translations ({percent}%)'**
  String sidebarLanguagesGenerating(String percent);

  /// Source JSON key "sidebar.languages.more" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String sidebarLanguagesMore(String count);

  /// Source JSON key "sidebar.languages.progress" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{translated} of {total} translated ({percent}%)'**
  String sidebarLanguagesProgress(String translated, String total, String percent);

  /// Source JSON key "sidebar.languages.status" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{live} live · {setup} in setup'**
  String sidebarLanguagesStatus(String live, String setup);

  /// No description provided for @sidebarLanguagesViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all languages'**
  String get sidebarLanguagesViewAll;

  /// No description provided for @sidebarLanguagesViewLanguages.
  ///
  /// In en, this message translates to:
  /// **'View languages'**
  String get sidebarLanguagesViewLanguages;

  /// No description provided for @sidebarSystemOperational.
  ///
  /// In en, this message translates to:
  /// **'System Operational'**
  String get sidebarSystemOperational;

  /// No description provided for @statusContentActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusContentActive;

  /// No description provided for @statusContentDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusContentDraft;

  /// No description provided for @statusLanguageDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusLanguageDraft;

  /// No description provided for @statusLanguageLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get statusLanguageLive;

  /// No description provided for @statusLanguageRetired.
  ///
  /// In en, this message translates to:
  /// **'Retired'**
  String get statusLanguageRetired;

  /// No description provided for @statusLanguageReview.
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get statusLanguageReview;

  /// No description provided for @statusLanguageTranslating.
  ///
  /// In en, this message translates to:
  /// **'Translating'**
  String get statusLanguageTranslating;

  /// No description provided for @statusPublished.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get statusPublished;

  /// No description provided for @statusWorkshopActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusWorkshopActive;

  /// No description provided for @statusWorkshopDepotHub.
  ///
  /// In en, this message translates to:
  /// **'Depot hub'**
  String get statusWorkshopDepotHub;

  /// No description provided for @statusWorkshopInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get statusWorkshopInactive;

  /// No description provided for @statusWorkshopRetired.
  ///
  /// In en, this message translates to:
  /// **'Retired'**
  String get statusWorkshopRetired;

  /// No description provided for @statusWorkshopStandby.
  ///
  /// In en, this message translates to:
  /// **'Standby'**
  String get statusWorkshopStandby;

  /// Source JSON key "step.counter" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String stepCounter(String current, String total);

  /// No description provided for @stepItemBasics.
  ///
  /// In en, this message translates to:
  /// **'Basics'**
  String get stepItemBasics;

  /// No description provided for @stepItemContent.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get stepItemContent;

  /// No description provided for @stepItemEvidence.
  ///
  /// In en, this message translates to:
  /// **'Evidence'**
  String get stepItemEvidence;

  /// No description provided for @stepItemIssueOptions.
  ///
  /// In en, this message translates to:
  /// **'Issue options'**
  String get stepItemIssueOptions;

  /// No description provided for @stepItemMeasurements.
  ///
  /// In en, this message translates to:
  /// **'Measurements'**
  String get stepItemMeasurements;

  /// No description provided for @stepItemReview.
  ///
  /// In en, this message translates to:
  /// **'Review & publish'**
  String get stepItemReview;

  /// No description provided for @stepTemplateCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get stepTemplateCategories;

  /// No description provided for @stepTemplateDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get stepTemplateDetails;

  /// No description provided for @stepTemplateReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get stepTemplateReview;

  /// No description provided for @tabChecklistCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get tabChecklistCategories;

  /// No description provided for @tabChecklistHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get tabChecklistHealth;

  /// No description provided for @tabChecklistIssueOptions.
  ///
  /// In en, this message translates to:
  /// **'Issue Options'**
  String get tabChecklistIssueOptions;

  /// No description provided for @tabChecklistItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get tabChecklistItems;

  /// No description provided for @tabChecklistOptionSets.
  ///
  /// In en, this message translates to:
  /// **'Option sets'**
  String get tabChecklistOptionSets;

  /// No description provided for @tabChecklistTemplates.
  ///
  /// In en, this message translates to:
  /// **'Inspection Templates'**
  String get tabChecklistTemplates;

  /// No description provided for @tabItemArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get tabItemArabic;

  /// No description provided for @tabItemEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get tabItemEnglish;

  /// No description provided for @tabOptionSetsChecklist.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get tabOptionSetsChecklist;

  /// No description provided for @tabOptionSetsEnums.
  ///
  /// In en, this message translates to:
  /// **'Enums'**
  String get tabOptionSetsEnums;

  /// No description provided for @tabOptionSetsStatuses.
  ///
  /// In en, this message translates to:
  /// **'Statuses'**
  String get tabOptionSetsStatuses;

  /// No description provided for @tabTemplates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get tabTemplates;

  /// No description provided for @tabWorkshopActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get tabWorkshopActivity;

  /// No description provided for @tabWorkshopOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get tabWorkshopOverview;

  /// No description provided for @tabWorkshopStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get tabWorkshopStaff;

  /// No description provided for @tabWorkshopTemplates.
  ///
  /// In en, this message translates to:
  /// **'Available templates'**
  String get tabWorkshopTemplates;

  /// No description provided for @tableAuditActor.
  ///
  /// In en, this message translates to:
  /// **'Actor'**
  String get tableAuditActor;

  /// No description provided for @tableAuditEntity.
  ///
  /// In en, this message translates to:
  /// **'Entity'**
  String get tableAuditEntity;

  /// No description provided for @tableAuditOccurredAt.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get tableAuditOccurredAt;

  /// No description provided for @tableItemEvidence.
  ///
  /// In en, this message translates to:
  /// **'Evidence'**
  String get tableItemEvidence;

  /// No description provided for @tableItemUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get tableItemUpdated;

  /// No description provided for @tableOptionValueUsedBy.
  ///
  /// In en, this message translates to:
  /// **'Used by'**
  String get tableOptionValueUsedBy;

  /// No description provided for @tableQueueDefaultText.
  ///
  /// In en, this message translates to:
  /// **'Default text'**
  String get tableQueueDefaultText;

  /// No description provided for @tableQueueEntityType.
  ///
  /// In en, this message translates to:
  /// **'Entity type'**
  String get tableQueueEntityType;

  /// No description provided for @tableQueueTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get tableQueueTranslation;

  /// No description provided for @tableUiMessagesReviewKey.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get tableUiMessagesReviewKey;

  /// No description provided for @tableUiMessagesReviewSource.
  ///
  /// In en, this message translates to:
  /// **'English source'**
  String get tableUiMessagesReviewSource;

  /// No description provided for @tableUiMessagesReviewTarget.
  ///
  /// In en, this message translates to:
  /// **'Target translation'**
  String get tableUiMessagesReviewTarget;

  /// No description provided for @taxonomyCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get taxonomyCode;

  /// No description provided for @taxonomyDropdownsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Values served for each dropdown set.'**
  String get taxonomyDropdownsSubtitle;

  /// No description provided for @taxonomyDropdownsTitle.
  ///
  /// In en, this message translates to:
  /// **'Dropdowns'**
  String get taxonomyDropdownsTitle;

  /// No description provided for @taxonomyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No records served for this selection.'**
  String get taxonomyEmpty;

  /// No description provided for @taxonomyEnumCode.
  ///
  /// In en, this message translates to:
  /// **'Enum'**
  String get taxonomyEnumCode;

  /// No description provided for @taxonomyEnumsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Platform-owned role, severity, result, grade and unit enums.'**
  String get taxonomyEnumsSubtitle;

  /// No description provided for @taxonomyEnumsTitle.
  ///
  /// In en, this message translates to:
  /// **'Enums'**
  String get taxonomyEnumsTitle;

  /// No description provided for @taxonomyError.
  ///
  /// In en, this message translates to:
  /// **'Reference data could not be loaded.'**
  String get taxonomyError;

  /// No description provided for @taxonomyLabelKey.
  ///
  /// In en, this message translates to:
  /// **'Label key'**
  String get taxonomyLabelKey;

  /// No description provided for @taxonomyLabelPreview.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get taxonomyLabelPreview;

  /// No description provided for @taxonomyManagedNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply immediately. Only published records are served to clients.'**
  String get taxonomyManagedNote;

  /// No description provided for @taxonomyNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get taxonomyNo;

  /// No description provided for @taxonomyOptionSetsLink.
  ///
  /// In en, this message translates to:
  /// **'Open option sets editor'**
  String get taxonomyOptionSetsLink;

  /// No description provided for @taxonomyOrder.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get taxonomyOrder;

  /// No description provided for @taxonomyPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Reference taxonomy'**
  String get taxonomyPageTitle;

  /// No description provided for @taxonomyRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get taxonomyRetry;

  /// No description provided for @taxonomySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Reference taxonomy'**
  String get taxonomySectionTitle;

  /// No description provided for @taxonomySelectable.
  ///
  /// In en, this message translates to:
  /// **'Selectable'**
  String get taxonomySelectable;

  /// No description provided for @taxonomySetCode.
  ///
  /// In en, this message translates to:
  /// **'Dropdown set'**
  String get taxonomySetCode;

  /// No description provided for @taxonomyStatusType.
  ///
  /// In en, this message translates to:
  /// **'Status type'**
  String get taxonomyStatusType;

  /// No description provided for @taxonomyStatusesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Platform-owned lifecycle statuses by type.'**
  String get taxonomyStatusesSubtitle;

  /// No description provided for @taxonomyStatusesTitle.
  ///
  /// In en, this message translates to:
  /// **'Statuses'**
  String get taxonomyStatusesTitle;

  /// No description provided for @taxonomyTone.
  ///
  /// In en, this message translates to:
  /// **'Tone'**
  String get taxonomyTone;

  /// No description provided for @taxonomyVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get taxonomyVersion;

  /// No description provided for @taxonomyVisibility.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get taxonomyVisibility;

  /// No description provided for @taxonomyYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get taxonomyYes;

  /// Source JSON key "templateItemsMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String templateItemsMany(String count);

  /// Source JSON key "templateItemsOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} item'**
  String templateItemsOne(String count);

  /// Source JSON key "templateVersionsMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} versions'**
  String templateVersionsMany(String count);

  /// Source JSON key "templateVersionsOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} version'**
  String templateVersionsOne(String count);

  /// Source JSON key "templatesCountMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} templates'**
  String templatesCountMany(String count);

  /// Source JSON key "templatesCountOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} template'**
  String templatesCountOne(String count);

  /// No description provided for @textNeedsTranslation.
  ///
  /// In en, this message translates to:
  /// **'Needs translation'**
  String get textNeedsTranslation;

  /// No description provided for @toastItemCreated.
  ///
  /// In en, this message translates to:
  /// **'Item created'**
  String get toastItemCreated;

  /// No description provided for @toastItemPublished.
  ///
  /// In en, this message translates to:
  /// **'Item version published'**
  String get toastItemPublished;

  /// No description provided for @toastItemRetired.
  ///
  /// In en, this message translates to:
  /// **'Item retired'**
  String get toastItemRetired;

  /// No description provided for @toastSeedFailed.
  ///
  /// In en, this message translates to:
  /// **'Seed failed'**
  String get toastSeedFailed;

  /// Source JSON key "toast.seed.success" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Seed completed: {created} created, {skipped} skipped'**
  String toastSeedSuccess(String created, String skipped);

  /// No description provided for @toastUiMessagesReviewApproved.
  ///
  /// In en, this message translates to:
  /// **'Review approved. The language is ready for publishing checks.'**
  String get toastUiMessagesReviewApproved;

  /// No description provided for @toastUiMessagesReviewSaved.
  ///
  /// In en, this message translates to:
  /// **'Review saved.'**
  String get toastUiMessagesReviewSaved;

  /// No description provided for @translationReviewApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get translationReviewApply;

  /// Source JSON key "translationReviewBulkApproveEligible" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Approve {count} eligible'**
  String translationReviewBulkApproveEligible(String count);

  /// Source JSON key "translationReviewBulkSkipped" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{skipped} safety-critical items need individual review'**
  String translationReviewBulkSkipped(String skipped);

  /// No description provided for @translationReviewDeskTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation review'**
  String get translationReviewDeskTitle;

  /// Source JSON key "translationReviewEmptyForState" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Nothing {state} for {language}'**
  String translationReviewEmptyForState(String state, String language);

  /// No description provided for @translationReviewEntityAll.
  ///
  /// In en, this message translates to:
  /// **'All types'**
  String get translationReviewEntityAll;

  /// Source JSON key "translationReviewFailedBanner" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} strings could not be translated'**
  String translationReviewFailedBanner(String count);

  /// No description provided for @translationReviewFailedRetryAll.
  ///
  /// In en, this message translates to:
  /// **'Retry all'**
  String get translationReviewFailedRetryAll;

  /// Source JSON key "translationReviewFailedRetryConfirmBody" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Requeue {count} failed translations? They will be translated again without spending another attempt.'**
  String translationReviewFailedRetryConfirmBody(String count);

  /// No description provided for @translationReviewFailedReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get translationReviewFailedReview;

  /// No description provided for @translationReviewFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get translationReviewFilters;

  /// No description provided for @translationReviewJobsDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get translationReviewJobsDone;

  /// No description provided for @translationReviewJobsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get translationReviewJobsFailed;

  /// No description provided for @translationReviewJobsQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get translationReviewJobsQueued;

  /// No description provided for @translationReviewJobsRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get translationReviewJobsRunning;

  /// No description provided for @translationReviewOriginMachine.
  ///
  /// In en, this message translates to:
  /// **'Machine'**
  String get translationReviewOriginMachine;

  /// No description provided for @translationReviewOriginManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get translationReviewOriginManual;

  /// Source JSON key "translationReviewPageLabel" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {pages}'**
  String translationReviewPageLabel(String page, String pages);

  /// Source JSON key "translationReviewPanelIdentity" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{entity} · {field} · {index} of {total}'**
  String translationReviewPanelIdentity(String entity, String field, String index, String total);

  /// Source JSON key "translationReviewProgressStripTitle" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Translating {language}'**
  String translationReviewProgressStripTitle(String language);

  /// No description provided for @translationReviewReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get translationReviewReset;

  /// Source JSON key "translationReviewRowsMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} rows'**
  String translationReviewRowsMany(String count);

  /// Source JSON key "translationReviewRowsOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} row'**
  String translationReviewRowsOne(String count);

  /// No description provided for @translationReviewSafetyIndividualReview.
  ///
  /// In en, this message translates to:
  /// **'Requires individual review'**
  String get translationReviewSafetyIndividualReview;

  /// Source JSON key "translationReviewSelectAllPage" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'Select all · {count} on this page'**
  String translationReviewSelectAllPage(String count);

  /// Source JSON key "translationReviewSubtitle" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{language} · {covered} of {targets} approved · {missing} missing'**
  String translationReviewSubtitle(String language, String covered, String targets, String missing);

  /// No description provided for @unauthorizedBody.
  ///
  /// In en, this message translates to:
  /// **'This account doesn\'t have access to the Platform Admin console. Sign out and sign in with a platform administrator account.'**
  String get unauthorizedBody;

  /// No description provided for @unauthorizedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not a platform administrator'**
  String get unauthorizedTitle;

  /// No description provided for @validationLanguagePublishBlocked.
  ///
  /// In en, this message translates to:
  /// **'Complete all required translations to publish.'**
  String get validationLanguagePublishBlocked;

  /// No description provided for @validationPasswordMinLength.
  ///
  /// In en, this message translates to:
  /// **'Use at least 12 characters.'**
  String get validationPasswordMinLength;

  /// No description provided for @validationPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get validationPasswordMismatch;

  /// No description provided for @validationPasswordPolicy.
  ///
  /// In en, this message translates to:
  /// **'Include an uppercase letter, a lowercase letter, a number and a symbol.'**
  String get validationPasswordPolicy;

  /// No description provided for @workshopAddAdministrator.
  ///
  /// In en, this message translates to:
  /// **'Add administrator'**
  String get workshopAddAdministrator;

  /// No description provided for @workshopRecordActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get workshopRecordActivity;

  /// No description provided for @workshopRecordActivityEmpty.
  ///
  /// In en, this message translates to:
  /// **'No workshop activity yet.'**
  String get workshopRecordActivityEmpty;

  /// No description provided for @workshopRecordAutoSync.
  ///
  /// In en, this message translates to:
  /// **'Auto-sync master catalog'**
  String get workshopRecordAutoSync;

  /// No description provided for @workshopRecordCopied.
  ///
  /// In en, this message translates to:
  /// **'Contact email copied'**
  String get workshopRecordCopied;

  /// No description provided for @workshopRecordNotFound.
  ///
  /// In en, this message translates to:
  /// **'Workshop not found'**
  String get workshopRecordNotFound;

  /// No description provided for @workshopRecordOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get workshopRecordOverview;

  /// No description provided for @workshopRecordResetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get workshopRecordResetPassword;

  /// No description provided for @workshopRecordStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get workshopRecordStaff;

  /// Source JSON key "workshopsActiveMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String workshopsActiveMany(String count);

  /// Source JSON key "workshopsActiveOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String workshopsActiveOne(String count);

  /// No description provided for @workshopsAddAdmin.
  ///
  /// In en, this message translates to:
  /// **'Add administrator'**
  String get workshopsAddAdmin;

  /// No description provided for @workshopsColContact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get workshopsColContact;

  /// No description provided for @workshopsColMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get workshopsColMembers;

  /// No description provided for @workshopsColName.
  ///
  /// In en, this message translates to:
  /// **'Workshop'**
  String get workshopsColName;

  /// No description provided for @workshopsColStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get workshopsColStatus;

  /// No description provided for @workshopsContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get workshopsContinue;

  /// Source JSON key "workshopsCountMany" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} workshops'**
  String workshopsCountMany(String count);

  /// Source JSON key "workshopsCountOne" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{count} workshop'**
  String workshopsCountOne(String count);

  /// Source JSON key "workshopsCountSummary" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{total} workshops · {active} active'**
  String workshopsCountSummary(String total, String active);

  /// No description provided for @workshopsCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get workshopsCreate;

  /// No description provided for @workshopsGridView.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get workshopsGridView;

  /// No description provided for @workshopsListView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get workshopsListView;

  /// Source JSON key "workshopsMembersSummary" (platform_admin bundle).
  ///
  /// In en, this message translates to:
  /// **'{admins} admins · {techs} technicians · {pending} pending'**
  String workshopsMembersSummary(String admins, String techs, String pending);

  /// No description provided for @workshopsNew.
  ///
  /// In en, this message translates to:
  /// **'New workshop'**
  String get workshopsNew;

  /// No description provided for @workshopsPartialAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Workshop created — administrator not added'**
  String get workshopsPartialAdminTitle;
}

class _PlatformAdminLocalizationsDelegate extends LocalizationsDelegate<PlatformAdminLocalizations> {
  const _PlatformAdminLocalizationsDelegate();

  @override
  Future<PlatformAdminLocalizations> load(Locale locale) {
    return SynchronousFuture<PlatformAdminLocalizations>(lookupPlatformAdminLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['ar', 'en', 'es', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_PlatformAdminLocalizationsDelegate old) => false;
}

PlatformAdminLocalizations lookupPlatformAdminLocalizations(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar': return PlatformAdminLocalizationsAr();
    case 'en': return PlatformAdminLocalizationsEn();
    case 'es': return PlatformAdminLocalizationsEs();
    case 'fr': return PlatformAdminLocalizationsFr();
  }

  throw FlutterError(
    'PlatformAdminLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
