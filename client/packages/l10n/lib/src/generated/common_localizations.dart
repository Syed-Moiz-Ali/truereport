import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'common_localizations_ar.dart';
import 'common_localizations_en.dart';
import 'common_localizations_es.dart';
import 'common_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of CommonLocalizations
/// returned by `CommonLocalizations.of(context)`.
///
/// Applications need to include `CommonLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/common_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: CommonLocalizations.localizationsDelegates,
///   supportedLocales: CommonLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the CommonLocalizations.supportedLocales
/// property.
abstract class CommonLocalizations {
  CommonLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static CommonLocalizations? of(BuildContext context) {
    return Localizations.of<CommonLocalizations>(context, CommonLocalizations);
  }

  static const LocalizationsDelegate<CommonLocalizations> delegate =
      _CommonLocalizationsDelegate();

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
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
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
    Locale('fr'),
  ];

  /// No description provided for @authForgotPasswordBody.
  ///
  /// In en, this message translates to:
  /// **'Enter your sign-in email and we\'ll send you a reset link.'**
  String get authForgotPasswordBody;

  /// No description provided for @authForgotPasswordSend.
  ///
  /// In en, this message translates to:
  /// **'Send reset link'**
  String get authForgotPasswordSend;

  /// No description provided for @authForgotPasswordSent.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for that email, we\'ve sent a reset link.'**
  String get authForgotPasswordSent;

  /// No description provided for @authForgotPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get authForgotPasswordTitle;

  /// No description provided for @authTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again shortly.'**
  String get authTooManyAttempts;

  /// No description provided for @buttonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get buttonBack;

  /// No description provided for @buttonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get buttonCancel;

  /// No description provided for @buttonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get buttonClose;

  /// No description provided for @buttonCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get buttonCopy;

  /// No description provided for @buttonCreateDraft.
  ///
  /// In en, this message translates to:
  /// **'Create draft'**
  String get buttonCreateDraft;

  /// No description provided for @buttonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get buttonDelete;

  /// No description provided for @buttonDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get buttonDisable;

  /// No description provided for @buttonDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get buttonDiscard;

  /// No description provided for @buttonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get buttonEdit;

  /// No description provided for @buttonMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get buttonMoveDown;

  /// No description provided for @buttonMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get buttonMoveUp;

  /// No description provided for @buttonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get buttonNext;

  /// No description provided for @buttonPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get buttonPrevious;

  /// No description provided for @buttonReactivate.
  ///
  /// In en, this message translates to:
  /// **'Reactivate'**
  String get buttonReactivate;

  /// No description provided for @buttonRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get buttonRefresh;

  /// No description provided for @buttonReorder.
  ///
  /// In en, this message translates to:
  /// **'Reorder'**
  String get buttonReorder;

  /// No description provided for @buttonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get buttonRetry;

  /// No description provided for @buttonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get buttonSave;

  /// No description provided for @buttonSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get buttonSaveDraft;

  /// No description provided for @buttonShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get buttonShowPassword;

  /// No description provided for @buttonSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get buttonSignOut;

  /// No description provided for @emptySearch.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get emptySearch;

  /// No description provided for @emptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No data yet'**
  String get emptyTitle;

  /// No description provided for @errorDeliveryChannelUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This delivery channel is not configured'**
  String get errorDeliveryChannelUnavailable;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorGeneric;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Email or password is incorrect.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Check your connection.'**
  String get errorNetwork;

  /// No description provided for @errorPasswordCurrentInvalid.
  ///
  /// In en, this message translates to:
  /// **'Your current password is incorrect.'**
  String get errorPasswordCurrentInvalid;

  /// No description provided for @errorPasswordPolicy.
  ///
  /// In en, this message translates to:
  /// **'Use 12 or more characters with an uppercase letter, a lowercase letter, a number and a symbol.'**
  String get errorPasswordPolicy;

  /// No description provided for @errorPasswordUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Choose a password different from your current one.'**
  String get errorPasswordUnchanged;

  /// No description provided for @errorTechnicianVehiclePhotoCorrupt.
  ///
  /// In en, this message translates to:
  /// **'The uploaded photo does not match the declared checksum'**
  String get errorTechnicianVehiclePhotoCorrupt;

  /// No description provided for @errorTechnicianVehiclePhotoInvalid.
  ///
  /// In en, this message translates to:
  /// **'The vehicle photo is invalid'**
  String get errorTechnicianVehiclePhotoInvalid;

  /// No description provided for @fieldConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get fieldConfirmPassword;

  /// No description provided for @fieldDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get fieldDisplayName;

  /// No description provided for @fieldEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get fieldEmail;

  /// No description provided for @fieldReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get fieldReason;

  /// No description provided for @fieldTemporaryPassword.
  ///
  /// In en, this message translates to:
  /// **'Temporary password'**
  String get fieldTemporaryPassword;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get filterSearch;

  /// No description provided for @labelCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get labelCategories;

  /// No description provided for @labelCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get labelCategory;

  /// No description provided for @labelDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get labelDetails;

  /// No description provided for @labelDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get labelDone;

  /// No description provided for @labelItems.
  ///
  /// In en, this message translates to:
  /// **'Inspection items'**
  String get labelItems;

  /// No description provided for @labelVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get labelVersions;

  /// No description provided for @optionActionAdjust.
  ///
  /// In en, this message translates to:
  /// **'Adjust'**
  String get optionActionAdjust;

  /// No description provided for @optionActionAlign.
  ///
  /// In en, this message translates to:
  /// **'Align'**
  String get optionActionAlign;

  /// No description provided for @optionActionCalibrate.
  ///
  /// In en, this message translates to:
  /// **'Calibrate'**
  String get optionActionCalibrate;

  /// No description provided for @optionActionClean.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get optionActionClean;

  /// No description provided for @optionActionFlush.
  ///
  /// In en, this message translates to:
  /// **'Flush'**
  String get optionActionFlush;

  /// No description provided for @optionActionMonitor.
  ///
  /// In en, this message translates to:
  /// **'Monitor'**
  String get optionActionMonitor;

  /// No description provided for @optionActionRecharge.
  ///
  /// In en, this message translates to:
  /// **'Recharge'**
  String get optionActionRecharge;

  /// No description provided for @optionActionRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair'**
  String get optionActionRepair;

  /// No description provided for @optionActionReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get optionActionReplace;

  /// No description provided for @optionCauseAge.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get optionCauseAge;

  /// No description provided for @optionCauseContamination.
  ///
  /// In en, this message translates to:
  /// **'Contamination'**
  String get optionCauseContamination;

  /// No description provided for @optionCauseCorrosion.
  ///
  /// In en, this message translates to:
  /// **'Corrosion'**
  String get optionCauseCorrosion;

  /// No description provided for @optionCauseElectricalFault.
  ///
  /// In en, this message translates to:
  /// **'Electrical fault'**
  String get optionCauseElectricalFault;

  /// No description provided for @optionCauseImpact.
  ///
  /// In en, this message translates to:
  /// **'Impact'**
  String get optionCauseImpact;

  /// No description provided for @optionCauseImproperRepair.
  ///
  /// In en, this message translates to:
  /// **'Improper repair'**
  String get optionCauseImproperRepair;

  /// No description provided for @optionCauseLeak.
  ///
  /// In en, this message translates to:
  /// **'Leak'**
  String get optionCauseLeak;

  /// No description provided for @optionCauseWear.
  ///
  /// In en, this message translates to:
  /// **'Wear'**
  String get optionCauseWear;

  /// No description provided for @optionComponentAlternator.
  ///
  /// In en, this message translates to:
  /// **'Alternator'**
  String get optionComponentAlternator;

  /// No description provided for @optionComponentBallJoint.
  ///
  /// In en, this message translates to:
  /// **'Ball Joint'**
  String get optionComponentBallJoint;

  /// No description provided for @optionComponentBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get optionComponentBattery;

  /// No description provided for @optionComponentBelt.
  ///
  /// In en, this message translates to:
  /// **'Belt'**
  String get optionComponentBelt;

  /// No description provided for @optionComponentBushing.
  ///
  /// In en, this message translates to:
  /// **'Bushing'**
  String get optionComponentBushing;

  /// No description provided for @optionComponentCaliper.
  ///
  /// In en, this message translates to:
  /// **'Caliper'**
  String get optionComponentCaliper;

  /// No description provided for @optionComponentFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get optionComponentFilter;

  /// No description provided for @optionComponentFluid.
  ///
  /// In en, this message translates to:
  /// **'Fluid'**
  String get optionComponentFluid;

  /// No description provided for @optionComponentGlass.
  ///
  /// In en, this message translates to:
  /// **'Glass'**
  String get optionComponentGlass;

  /// No description provided for @optionComponentHose.
  ///
  /// In en, this message translates to:
  /// **'Hose'**
  String get optionComponentHose;

  /// No description provided for @optionComponentLamp.
  ///
  /// In en, this message translates to:
  /// **'Lamp'**
  String get optionComponentLamp;

  /// No description provided for @optionComponentPad.
  ///
  /// In en, this message translates to:
  /// **'Brake Pad'**
  String get optionComponentPad;

  /// No description provided for @optionComponentPulley.
  ///
  /// In en, this message translates to:
  /// **'Pulley'**
  String get optionComponentPulley;

  /// No description provided for @optionComponentRotor.
  ///
  /// In en, this message translates to:
  /// **'Rotor'**
  String get optionComponentRotor;

  /// No description provided for @optionComponentSeal.
  ///
  /// In en, this message translates to:
  /// **'Seal'**
  String get optionComponentSeal;

  /// No description provided for @optionComponentSensor.
  ///
  /// In en, this message translates to:
  /// **'Sensor'**
  String get optionComponentSensor;

  /// No description provided for @optionComponentSpring.
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get optionComponentSpring;

  /// No description provided for @optionComponentStrut.
  ///
  /// In en, this message translates to:
  /// **'Strut'**
  String get optionComponentStrut;

  /// No description provided for @optionConditionElectrical.
  ///
  /// In en, this message translates to:
  /// **'Electrical'**
  String get optionConditionElectrical;

  /// No description provided for @optionConditionInner.
  ///
  /// In en, this message translates to:
  /// **'Inner'**
  String get optionConditionInner;

  /// No description provided for @optionConditionLower.
  ///
  /// In en, this message translates to:
  /// **'Lower'**
  String get optionConditionLower;

  /// No description provided for @optionConditionMechanical.
  ///
  /// In en, this message translates to:
  /// **'Mechanical'**
  String get optionConditionMechanical;

  /// No description provided for @optionConditionOuter.
  ///
  /// In en, this message translates to:
  /// **'Outer'**
  String get optionConditionOuter;

  /// No description provided for @optionConditionStructural.
  ///
  /// In en, this message translates to:
  /// **'Structural'**
  String get optionConditionStructural;

  /// No description provided for @optionConditionSurface.
  ///
  /// In en, this message translates to:
  /// **'Surface'**
  String get optionConditionSurface;

  /// No description provided for @optionConditionUpper.
  ///
  /// In en, this message translates to:
  /// **'Upper'**
  String get optionConditionUpper;

  /// No description provided for @optionIssueTypeActiveDtc.
  ///
  /// In en, this message translates to:
  /// **'Active DTC'**
  String get optionIssueTypeActiveDtc;

  /// No description provided for @optionIssueTypeBent.
  ///
  /// In en, this message translates to:
  /// **'Bent'**
  String get optionIssueTypeBent;

  /// No description provided for @optionIssueTypeContaminated.
  ///
  /// In en, this message translates to:
  /// **'Contaminated'**
  String get optionIssueTypeContaminated;

  /// No description provided for @optionIssueTypeCorroded.
  ///
  /// In en, this message translates to:
  /// **'Corroded'**
  String get optionIssueTypeCorroded;

  /// No description provided for @optionIssueTypeCracked.
  ///
  /// In en, this message translates to:
  /// **'Cracked'**
  String get optionIssueTypeCracked;

  /// No description provided for @optionIssueTypeDamaged.
  ///
  /// In en, this message translates to:
  /// **'Damaged'**
  String get optionIssueTypeDamaged;

  /// No description provided for @optionIssueTypeHistoricalDtc.
  ///
  /// In en, this message translates to:
  /// **'Historical DTC'**
  String get optionIssueTypeHistoricalDtc;

  /// No description provided for @optionIssueTypeLeaking.
  ///
  /// In en, this message translates to:
  /// **'Leaking'**
  String get optionIssueTypeLeaking;

  /// No description provided for @optionIssueTypeLiveSet1794471507926.
  ///
  /// In en, this message translates to:
  /// **'Live Set 1794471507926'**
  String get optionIssueTypeLiveSet1794471507926;

  /// No description provided for @optionIssueTypeLoose.
  ///
  /// In en, this message translates to:
  /// **'Loose'**
  String get optionIssueTypeLoose;

  /// No description provided for @optionIssueTypeMisaligned.
  ///
  /// In en, this message translates to:
  /// **'Misaligned'**
  String get optionIssueTypeMisaligned;

  /// No description provided for @optionIssueTypeMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get optionIssueTypeMissing;

  /// No description provided for @optionIssueTypeNoFault.
  ///
  /// In en, this message translates to:
  /// **'No fault'**
  String get optionIssueTypeNoFault;

  /// No description provided for @optionIssueTypeNoisy.
  ///
  /// In en, this message translates to:
  /// **'Noisy'**
  String get optionIssueTypeNoisy;

  /// No description provided for @optionIssueTypeSeized.
  ///
  /// In en, this message translates to:
  /// **'Seized'**
  String get optionIssueTypeSeized;

  /// No description provided for @optionIssueTypeWorn.
  ///
  /// In en, this message translates to:
  /// **'Worn'**
  String get optionIssueTypeWorn;

  /// No description provided for @optionIssueTypeWornOut.
  ///
  /// In en, this message translates to:
  /// **'Worn out'**
  String get optionIssueTypeWornOut;

  /// No description provided for @optionLocationCabin.
  ///
  /// In en, this message translates to:
  /// **'Cabin'**
  String get optionLocationCabin;

  /// No description provided for @optionLocationEngineBay.
  ///
  /// In en, this message translates to:
  /// **'Engine Bay'**
  String get optionLocationEngineBay;

  /// No description provided for @optionLocationExterior.
  ///
  /// In en, this message translates to:
  /// **'Exterior'**
  String get optionLocationExterior;

  /// No description provided for @optionLocationFront.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get optionLocationFront;

  /// No description provided for @optionLocationFrontLeft.
  ///
  /// In en, this message translates to:
  /// **'Front Left'**
  String get optionLocationFrontLeft;

  /// No description provided for @optionLocationFrontRight.
  ///
  /// In en, this message translates to:
  /// **'Front Right'**
  String get optionLocationFrontRight;

  /// No description provided for @optionLocationLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get optionLocationLeft;

  /// No description provided for @optionLocationRear.
  ///
  /// In en, this message translates to:
  /// **'Rear'**
  String get optionLocationRear;

  /// No description provided for @optionLocationRearLeft.
  ///
  /// In en, this message translates to:
  /// **'Rear Left'**
  String get optionLocationRearLeft;

  /// No description provided for @optionLocationRearRight.
  ///
  /// In en, this message translates to:
  /// **'Rear Right'**
  String get optionLocationRearRight;

  /// No description provided for @optionLocationRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get optionLocationRight;

  /// No description provided for @optionLocationUnderbody.
  ///
  /// In en, this message translates to:
  /// **'Underbody'**
  String get optionLocationUnderbody;

  /// No description provided for @optionLocationWheelArch.
  ///
  /// In en, this message translates to:
  /// **'Wheel Arch'**
  String get optionLocationWheelArch;

  /// No description provided for @optionSeverityMajor.
  ///
  /// In en, this message translates to:
  /// **'Major'**
  String get optionSeverityMajor;

  /// No description provided for @optionSeverityMinor.
  ///
  /// In en, this message translates to:
  /// **'Minor'**
  String get optionSeverityMinor;

  /// No description provided for @optionSeverityModerate.
  ///
  /// In en, this message translates to:
  /// **'Moderate'**
  String get optionSeverityModerate;

  /// No description provided for @optionSeveritySafetyCritical.
  ///
  /// In en, this message translates to:
  /// **'Safety critical'**
  String get optionSeveritySafetyCritical;

  /// No description provided for @optionUnitA.
  ///
  /// In en, this message translates to:
  /// **'A'**
  String get optionUnitA;

  /// No description provided for @optionUnitBar.
  ///
  /// In en, this message translates to:
  /// **'bar'**
  String get optionUnitBar;

  /// No description provided for @optionUnitCca.
  ///
  /// In en, this message translates to:
  /// **'CCA'**
  String get optionUnitCca;

  /// No description provided for @optionUnitDegC.
  ///
  /// In en, this message translates to:
  /// **'C'**
  String get optionUnitDegC;

  /// No description provided for @optionUnitKm.
  ///
  /// In en, this message translates to:
  /// **'km'**
  String get optionUnitKm;

  /// No description provided for @optionUnitMm.
  ///
  /// In en, this message translates to:
  /// **'mm'**
  String get optionUnitMm;

  /// No description provided for @optionUnitNm.
  ///
  /// In en, this message translates to:
  /// **'Nm'**
  String get optionUnitNm;

  /// No description provided for @optionUnitPercent.
  ///
  /// In en, this message translates to:
  /// **'%'**
  String get optionUnitPercent;

  /// No description provided for @optionUnitPsi.
  ///
  /// In en, this message translates to:
  /// **'psi'**
  String get optionUnitPsi;

  /// No description provided for @optionUnitRpm.
  ///
  /// In en, this message translates to:
  /// **'rpm'**
  String get optionUnitRpm;

  /// No description provided for @optionUnitUm.
  ///
  /// In en, this message translates to:
  /// **'um'**
  String get optionUnitUm;

  /// No description provided for @optionUnitV.
  ///
  /// In en, this message translates to:
  /// **'V'**
  String get optionUnitV;

  /// No description provided for @optionUrgencyImmediate.
  ///
  /// In en, this message translates to:
  /// **'Immediate'**
  String get optionUrgencyImmediate;

  /// No description provided for @optionUrgencyMonitor.
  ///
  /// In en, this message translates to:
  /// **'Monitor'**
  String get optionUrgencyMonitor;

  /// No description provided for @optionUrgencyNextService.
  ///
  /// In en, this message translates to:
  /// **'Next service'**
  String get optionUrgencyNextService;

  /// No description provided for @optionUrgencyWithin7Days.
  ///
  /// In en, this message translates to:
  /// **'Within 7 days'**
  String get optionUrgencyWithin7Days;

  /// No description provided for @optionYesNoNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get optionYesNoNo;

  /// No description provided for @optionYesNoYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get optionYesNoYes;

  /// No description provided for @roleAreaManager.
  ///
  /// In en, this message translates to:
  /// **'Area manager'**
  String get roleAreaManager;

  /// No description provided for @roleOrgAdmin.
  ///
  /// In en, this message translates to:
  /// **'Organisation admin'**
  String get roleOrgAdmin;

  /// No description provided for @roleOrgOwner.
  ///
  /// In en, this message translates to:
  /// **'Organisation owner'**
  String get roleOrgOwner;

  /// No description provided for @rolePlatformAdmin.
  ///
  /// In en, this message translates to:
  /// **'Platform Admin'**
  String get rolePlatformAdmin;

  /// No description provided for @roleTechnician.
  ///
  /// In en, this message translates to:
  /// **'Technician'**
  String get roleTechnician;

  /// No description provided for @roleWorkshopAdmin.
  ///
  /// In en, this message translates to:
  /// **'Workshop Admin'**
  String get roleWorkshopAdmin;

  /// No description provided for @stateError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get stateError;

  /// No description provided for @stateLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get stateLoading;

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// No description provided for @statusBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get statusBlocked;

  /// No description provided for @statusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get statusDisabled;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @statusHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get statusHealthy;

  /// No description provided for @statusInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get statusInactive;

  /// No description provided for @statusNotBlocked.
  ///
  /// In en, this message translates to:
  /// **'Not blocked'**
  String get statusNotBlocked;

  /// No description provided for @statusPendingApproval.
  ///
  /// In en, this message translates to:
  /// **'Pending approval'**
  String get statusPendingApproval;

  /// No description provided for @statusRetired.
  ///
  /// In en, this message translates to:
  /// **'Retired'**
  String get statusRetired;

  /// No description provided for @statusUnhealthy.
  ///
  /// In en, this message translates to:
  /// **'Issues found'**
  String get statusUnhealthy;

  /// No description provided for @tableAction.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get tableAction;

  /// No description provided for @tableActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get tableActions;

  /// No description provided for @tableRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get tableRole;

  /// No description provided for @tableStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get tableStatus;

  /// No description provided for @validationInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get validationInvalidEmail;

  /// No description provided for @validationRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get validationRequired;

  /// No description provided for @validationRequiredField.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get validationRequiredField;
}

class _CommonLocalizationsDelegate
    extends LocalizationsDelegate<CommonLocalizations> {
  const _CommonLocalizationsDelegate();

  @override
  Future<CommonLocalizations> load(Locale locale) {
    return SynchronousFuture<CommonLocalizations>(
      lookupCommonLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'es', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_CommonLocalizationsDelegate old) => false;
}

CommonLocalizations lookupCommonLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return CommonLocalizationsAr();
    case 'en':
      return CommonLocalizationsEn();
    case 'es':
      return CommonLocalizationsEs();
    case 'fr':
      return CommonLocalizationsFr();
  }

  throw FlutterError(
    'CommonLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
