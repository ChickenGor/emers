import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ms.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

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
    Locale('en'),
    Locale('ms'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'EMERS SOS'**
  String get appTitle;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @emailOrUsername.
  ///
  /// In en, this message translates to:
  /// **'Email or Username'**
  String get emailOrUsername;

  /// No description provided for @usernameInUse.
  ///
  /// In en, this message translates to:
  /// **'Username is already taken'**
  String get usernameInUse;

  /// No description provided for @usernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Username is required'**
  String get usernameRequired;

  /// No description provided for @invalidUsername.
  ///
  /// In en, this message translates to:
  /// **'Username must start with @ and be at least 4 characters'**
  String get invalidUsername;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @emergencyGuest.
  ///
  /// In en, this message translates to:
  /// **'EMERGENCY? ENTER AS GUEST'**
  String get emergencyGuest;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @medicalId.
  ///
  /// In en, this message translates to:
  /// **'Medical ID'**
  String get medicalId;

  /// No description provided for @nearestAed.
  ///
  /// In en, this message translates to:
  /// **'Nearest AED'**
  String get nearestAed;

  /// No description provided for @nearbyHospitals.
  ///
  /// In en, this message translates to:
  /// **'Nearby Hospitals'**
  String get nearbyHospitals;

  /// No description provided for @reportAed.
  ///
  /// In en, this message translates to:
  /// **'Report AED'**
  String get reportAed;

  /// No description provided for @aiChat.
  ///
  /// In en, this message translates to:
  /// **'AI Chat'**
  String get aiChat;

  /// No description provided for @firstAidAssistant.
  ///
  /// In en, this message translates to:
  /// **'First Aid Assistant'**
  String get firstAidAssistant;

  /// No description provided for @medicalAssistant.
  ///
  /// In en, this message translates to:
  /// **'Medical Assistant'**
  String get medicalAssistant;

  /// No description provided for @chatWelcomeSub.
  ///
  /// In en, this message translates to:
  /// **'How can I assist with your first aid or medical question today?'**
  String get chatWelcomeSub;

  /// No description provided for @injuryScan.
  ///
  /// In en, this message translates to:
  /// **'Injury Scan'**
  String get injuryScan;

  /// No description provided for @audioTriage.
  ///
  /// In en, this message translates to:
  /// **'Audio Triage'**
  String get audioTriage;

  /// No description provided for @firstAidManuals.
  ///
  /// In en, this message translates to:
  /// **'First Aid Manuals'**
  String get firstAidManuals;

  /// No description provided for @multilingualAssist.
  ///
  /// In en, this message translates to:
  /// **'Multilingual Assist'**
  String get multilingualAssist;

  /// No description provided for @triageHistory.
  ///
  /// In en, this message translates to:
  /// **'Triage History'**
  String get triageHistory;

  /// No description provided for @previousQueries.
  ///
  /// In en, this message translates to:
  /// **'PREVIOUS QUERIES'**
  String get previousQueries;

  /// No description provided for @selectAssistantLanguage.
  ///
  /// In en, this message translates to:
  /// **'Select Assistant Language'**
  String get selectAssistantLanguage;

  /// No description provided for @chatLanguageSet.
  ///
  /// In en, this message translates to:
  /// **'I will now assist you in {language}.'**
  String chatLanguageSet(String language);

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get welcome;

  /// No description provided for @systemDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'System Diagnostics'**
  String get systemDiagnostics;

  /// No description provided for @testSos.
  ///
  /// In en, this message translates to:
  /// **'TEST SOS'**
  String get testSos;

  /// No description provided for @battery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get battery;

  /// No description provided for @signal.
  ///
  /// In en, this message translates to:
  /// **'Signal'**
  String get signal;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @quickActions.
  ///
  /// In en, this message translates to:
  /// **'QUICK ACTIONS'**
  String get quickActions;

  /// No description provided for @chatWithEmera.
  ///
  /// In en, this message translates to:
  /// **'Chat with EMERA AI'**
  String get chatWithEmera;

  /// No description provided for @injuryRecognition.
  ///
  /// In en, this message translates to:
  /// **'Injury Recognition'**
  String get injuryRecognition;

  /// No description provided for @previousReports.
  ///
  /// In en, this message translates to:
  /// **'Previous Reports'**
  String get previousReports;

  /// No description provided for @trainingModule.
  ///
  /// In en, this message translates to:
  /// **'Training Module'**
  String get trainingModule;

  /// No description provided for @emergencySignalActive.
  ///
  /// In en, this message translates to:
  /// **'EMERGENCY SIGNAL ACTIVE'**
  String get emergencySignalActive;

  /// No description provided for @cprRhythmActive.
  ///
  /// In en, this message translates to:
  /// **'CPR Rhythm Active'**
  String get cprRhythmActive;

  /// No description provided for @startAedBeep.
  ///
  /// In en, this message translates to:
  /// **'Start AED Beep for CPR Rhythm'**
  String get startAedBeep;

  /// No description provided for @lat.
  ///
  /// In en, this message translates to:
  /// **'LAT'**
  String get lat;

  /// No description provided for @long.
  ///
  /// In en, this message translates to:
  /// **'LONG'**
  String get long;

  /// No description provided for @accuracy.
  ///
  /// In en, this message translates to:
  /// **'ACCURACY'**
  String get accuracy;

  /// No description provided for @high.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get high;

  /// No description provided for @emergencyActions.
  ///
  /// In en, this message translates to:
  /// **'Emergency actions'**
  String get emergencyActions;

  /// No description provided for @slideToCall999.
  ///
  /// In en, this message translates to:
  /// **'SLIDE TO CALL 999'**
  String get slideToCall999;

  /// No description provided for @slideToReport.
  ///
  /// In en, this message translates to:
  /// **'SLIDE TO REPORT'**
  String get slideToReport;

  /// No description provided for @cprGuidance.
  ///
  /// In en, this message translates to:
  /// **'CPR Guidance DRSABCD'**
  String get cprGuidance;

  /// No description provided for @emergencyHelper.
  ///
  /// In en, this message translates to:
  /// **'Emergency Helper'**
  String get emergencyHelper;

  /// No description provided for @flashOn.
  ///
  /// In en, this message translates to:
  /// **'Flash On'**
  String get flashOn;

  /// No description provided for @flashOff.
  ///
  /// In en, this message translates to:
  /// **'Flash Off'**
  String get flashOff;

  /// No description provided for @sirenOn.
  ///
  /// In en, this message translates to:
  /// **'Siren On'**
  String get sirenOn;

  /// No description provided for @sirenOff.
  ///
  /// In en, this message translates to:
  /// **'Siren Off'**
  String get sirenOff;

  /// No description provided for @aedBeepSpeed.
  ///
  /// In en, this message translates to:
  /// **'AED Beep Speed'**
  String get aedBeepSpeed;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @cprGuidanceTitle.
  ///
  /// In en, this message translates to:
  /// **'CPR Guidance'**
  String get cprGuidanceTitle;

  /// No description provided for @swipeSteps.
  ///
  /// In en, this message translates to:
  /// **'Swipe to move through the DRSABCD steps'**
  String get swipeSteps;

  /// No description provided for @step.
  ///
  /// In en, this message translates to:
  /// **'STEP'**
  String get step;

  /// No description provided for @cprTip.
  ///
  /// In en, this message translates to:
  /// **'Tip: Keep calm and follow the step fully, then swipe for the next action.'**
  String get cprTip;

  /// No description provided for @searchThisArea.
  ///
  /// In en, this message translates to:
  /// **'SEARCH THIS AREA'**
  String get searchThisArea;

  /// No description provided for @nearestAedLocator.
  ///
  /// In en, this message translates to:
  /// **'Nearest AED Locator'**
  String get nearestAedLocator;

  /// No description provided for @reportAedButton.
  ///
  /// In en, this message translates to:
  /// **'REPORT AED'**
  String get reportAedButton;

  /// No description provided for @communityVerified.
  ///
  /// In en, this message translates to:
  /// **'COMMUNITY VERIFIED'**
  String get communityVerified;

  /// No description provided for @nearestAedOption.
  ///
  /// In en, this message translates to:
  /// **'NEAREST AED'**
  String get nearestAedOption;

  /// No description provided for @aedOption.
  ///
  /// In en, this message translates to:
  /// **'AED OPTION'**
  String get aedOption;

  /// No description provided for @getDirections.
  ///
  /// In en, this message translates to:
  /// **'GET DIRECTIONS'**
  String get getDirections;

  /// No description provided for @noAedsFound.
  ///
  /// In en, this message translates to:
  /// **'No AEDs found in this area. Search keyword: \'AED\'.'**
  String get noAedsFound;

  /// No description provided for @maps.
  ///
  /// In en, this message translates to:
  /// **'Maps'**
  String get maps;

  /// No description provided for @call.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get call;

  /// No description provided for @noHospitalsFound.
  ///
  /// In en, this message translates to:
  /// **'No hospitals found in this area.'**
  String get noHospitalsFound;

  /// No description provided for @medicalIdProtected.
  ///
  /// In en, this message translates to:
  /// **'Medical ID Protected'**
  String get medicalIdProtected;

  /// No description provided for @medicalIdProtectedSub.
  ///
  /// In en, this message translates to:
  /// **'Login to view and edit your personal medical information.'**
  String get medicalIdProtectedSub;

  /// No description provided for @loginSignUp.
  ///
  /// In en, this message translates to:
  /// **'Login / Sign Up'**
  String get loginSignUp;

  /// No description provided for @updateName.
  ///
  /// In en, this message translates to:
  /// **'Update Name'**
  String get updateName;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @editName.
  ///
  /// In en, this message translates to:
  /// **'Edit Name'**
  String get editName;

  /// No description provided for @editReport.
  ///
  /// In en, this message translates to:
  /// **'Edit Report'**
  String get editReport;

  /// No description provided for @verifyReport.
  ///
  /// In en, this message translates to:
  /// **'Mark as Verified'**
  String get verifyReport;

  /// No description provided for @healthAnalyzer.
  ///
  /// In en, this message translates to:
  /// **'Health Analyzer'**
  String get healthAnalyzer;

  /// No description provided for @admin.
  ///
  /// In en, this message translates to:
  /// **'Administration'**
  String get admin;

  /// No description provided for @aedReviewDashboard.
  ///
  /// In en, this message translates to:
  /// **'AED Review Dashboard'**
  String get aedReviewDashboard;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePassword;

  /// No description provided for @biometricLock.
  ///
  /// In en, this message translates to:
  /// **'Biometric Lock'**
  String get biometricLock;

  /// No description provided for @emergencyContacts.
  ///
  /// In en, this message translates to:
  /// **'Emergency Contacts'**
  String get emergencyContacts;

  /// No description provided for @emergencyContact.
  ///
  /// In en, this message translates to:
  /// **'Emergency Contact'**
  String get emergencyContact;

  /// No description provided for @testMode.
  ///
  /// In en, this message translates to:
  /// **'Test Mode (Debug)'**
  String get testMode;

  /// No description provided for @exitGuestMode.
  ///
  /// In en, this message translates to:
  /// **'Exit Guest Mode'**
  String get exitGuestMode;

  /// No description provided for @personalDetails.
  ///
  /// In en, this message translates to:
  /// **'Personal Details'**
  String get personalDetails;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullName;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phoneNumber;

  /// No description provided for @streetAddress.
  ///
  /// In en, this message translates to:
  /// **'Street Address'**
  String get streetAddress;

  /// No description provided for @postcode.
  ///
  /// In en, this message translates to:
  /// **'Postcode'**
  String get postcode;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @state.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get state;

  /// No description provided for @contactName.
  ///
  /// In en, this message translates to:
  /// **'Contact Name'**
  String get contactName;

  /// No description provided for @relationship.
  ///
  /// In en, this message translates to:
  /// **'Relationship'**
  String get relationship;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of Birth'**
  String get dateOfBirth;

  /// No description provided for @bloodGroup.
  ///
  /// In en, this message translates to:
  /// **'Blood Group'**
  String get bloodGroup;

  /// No description provided for @specifyRareBlood.
  ///
  /// In en, this message translates to:
  /// **'Specify Rare Blood Type'**
  String get specifyRareBlood;

  /// No description provided for @medicalConditions.
  ///
  /// In en, this message translates to:
  /// **'Medical Conditions'**
  String get medicalConditions;

  /// No description provided for @medications.
  ///
  /// In en, this message translates to:
  /// **'Medications'**
  String get medications;

  /// No description provided for @identityVerification.
  ///
  /// In en, this message translates to:
  /// **'Identity Verification'**
  String get identityVerification;

  /// No description provided for @takeSelfie.
  ///
  /// In en, this message translates to:
  /// **'Take Selfie'**
  String get takeSelfie;

  /// No description provided for @completeSetup.
  ///
  /// In en, this message translates to:
  /// **'Complete Setup'**
  String get completeSetup;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @medicalInfoGuide.
  ///
  /// In en, this message translates to:
  /// **'Please provide accurate information for emergency responders.'**
  String get medicalInfoGuide;

  /// No description provided for @selfieGuide.
  ///
  /// In en, this message translates to:
  /// **'A clear photo of yourself helps responders identify you quickly.'**
  String get selfieGuide;

  /// No description provided for @analysisResults.
  ///
  /// In en, this message translates to:
  /// **'ANALYSIS RESULTS'**
  String get analysisResults;

  /// No description provided for @mostLikely.
  ///
  /// In en, this message translates to:
  /// **'MOST LIKELY'**
  String get mostLikely;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editProfile;

  /// No description provided for @supportAndFeedback.
  ///
  /// In en, this message translates to:
  /// **'Support & Feedback'**
  String get supportAndFeedback;

  /// No description provided for @submitFeedback.
  ///
  /// In en, this message translates to:
  /// **'Submit Feedback'**
  String get submitFeedback;

  /// No description provided for @reportBug.
  ///
  /// In en, this message translates to:
  /// **'Report a Bug'**
  String get reportBug;

  /// No description provided for @points.
  ///
  /// In en, this message translates to:
  /// **'Points'**
  String get points;

  /// No description provided for @addUsername.
  ///
  /// In en, this message translates to:
  /// **'Add Username'**
  String get addUsername;

  /// No description provided for @usernameAvailable.
  ///
  /// In en, this message translates to:
  /// **'Username is available'**
  String get usernameAvailable;

  /// No description provided for @usernameTaken.
  ///
  /// In en, this message translates to:
  /// **'Username is already taken'**
  String get usernameTaken;

  /// No description provided for @feedbackSuccess.
  ///
  /// In en, this message translates to:
  /// **'Thank you for your feedback!'**
  String get feedbackSuccess;

  /// No description provided for @bugReportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Bug reported successfully. Thank you!'**
  String get bugReportSuccess;

  /// No description provided for @weight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get weight;

  /// No description provided for @height.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get height;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ms', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ms':
      return AppLocalizationsMs();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
