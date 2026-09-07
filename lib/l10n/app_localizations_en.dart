// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'EMERS SOS';

  @override
  String get login => 'Login';

  @override
  String get signUp => 'Sign Up';

  @override
  String get username => 'Username';

  @override
  String get emailOrUsername => 'Email or Username';

  @override
  String get usernameInUse => 'Username is already taken';

  @override
  String get usernameRequired => 'Username is required';

  @override
  String get invalidUsername =>
      'Username must start with @ and be at least 4 characters';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get emergencyGuest => 'EMERGENCY? ENTER AS GUEST';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get logout => 'Logout';

  @override
  String get medicalId => 'Medical ID';

  @override
  String get nearestAed => 'Nearest AED';

  @override
  String get nearbyHospitals => 'Nearby Hospitals';

  @override
  String get reportAed => 'Report AED';

  @override
  String get aiChat => 'AI Chat';

  @override
  String get firstAidAssistant => 'First Aid Assistant';

  @override
  String get medicalAssistant => 'Medical Assistant';

  @override
  String get chatWelcomeSub =>
      'How can I assist with your first aid or medical question today?';

  @override
  String get injuryScan => 'Injury Scan';

  @override
  String get audioTriage => 'Audio Triage';

  @override
  String get firstAidManuals => 'First Aid Manuals';

  @override
  String get multilingualAssist => 'Multilingual Assist';

  @override
  String get triageHistory => 'Triage History';

  @override
  String get previousQueries => 'PREVIOUS QUERIES';

  @override
  String get selectAssistantLanguage => 'Select Assistant Language';

  @override
  String chatLanguageSet(String language) {
    return 'I will now assist you in $language.';
  }

  @override
  String get dashboard => 'Dashboard';

  @override
  String get welcome => 'Welcome';

  @override
  String get systemDiagnostics => 'System Diagnostics';

  @override
  String get testSos => 'TEST SOS';

  @override
  String get battery => 'Battery';

  @override
  String get signal => 'Signal';

  @override
  String get status => 'Status';

  @override
  String get quickActions => 'QUICK ACTIONS';

  @override
  String get chatWithEmera => 'Chat with EMERA AI';

  @override
  String get injuryRecognition => 'Injury Recognition';

  @override
  String get previousReports => 'Previous Reports';

  @override
  String get trainingModule => 'Training Module';

  @override
  String get emergencySignalActive => 'EMERGENCY SIGNAL ACTIVE';

  @override
  String get cprRhythmActive => 'CPR Rhythm Active';

  @override
  String get startAedBeep => 'Start AED Beep for CPR Rhythm';

  @override
  String get lat => 'LAT';

  @override
  String get long => 'LONG';

  @override
  String get accuracy => 'ACCURACY';

  @override
  String get high => 'High';

  @override
  String get emergencyActions => 'Emergency actions';

  @override
  String get slideToCall999 => 'SLIDE TO CALL 999';

  @override
  String get slideToReport => 'SLIDE TO REPORT';

  @override
  String get cprGuidance => 'CPR Guidance DRSABCD';

  @override
  String get emergencyHelper => 'Emergency Helper';

  @override
  String get flashOn => 'Flash On';

  @override
  String get flashOff => 'Flash Off';

  @override
  String get sirenOn => 'Siren On';

  @override
  String get sirenOff => 'Siren Off';

  @override
  String get aedBeepSpeed => 'AED Beep Speed';

  @override
  String get stop => 'Stop';

  @override
  String get start => 'Start';

  @override
  String get cprGuidanceTitle => 'CPR Guidance';

  @override
  String get swipeSteps => 'Swipe to move through the DRSABCD steps';

  @override
  String get step => 'STEP';

  @override
  String get cprTip =>
      'Tip: Keep calm and follow the step fully, then swipe for the next action.';

  @override
  String get searchThisArea => 'SEARCH THIS AREA';

  @override
  String get nearestAedLocator => 'Nearest AED Locator';

  @override
  String get reportAedButton => 'REPORT AED';

  @override
  String get communityVerified => 'COMMUNITY VERIFIED';

  @override
  String get nearestAedOption => 'NEAREST AED';

  @override
  String get aedOption => 'AED OPTION';

  @override
  String get getDirections => 'GET DIRECTIONS';

  @override
  String get noAedsFound =>
      'No AEDs found in this area. Search keyword: \'AED\'.';

  @override
  String get maps => 'Maps';

  @override
  String get call => 'Call';

  @override
  String get noHospitalsFound => 'No hospitals found in this area.';

  @override
  String get medicalIdProtected => 'Medical ID Protected';

  @override
  String get medicalIdProtectedSub =>
      'Login to view and edit your personal medical information.';

  @override
  String get loginSignUp => 'Login / Sign Up';

  @override
  String get updateName => 'Update Name';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get editName => 'Edit Name';

  @override
  String get editReport => 'Edit Report';

  @override
  String get verifyReport => 'Mark as Verified';

  @override
  String get healthAnalyzer => 'Health Analyzer';

  @override
  String get admin => 'Administration';

  @override
  String get aedReviewDashboard => 'AED Review Dashboard';

  @override
  String get changePassword => 'Change Password';

  @override
  String get biometricLock => 'Biometric Lock';

  @override
  String get emergencyContacts => 'Emergency Contacts';

  @override
  String get emergencyContact => 'Emergency Contact';

  @override
  String get testMode => 'Test Mode (Debug)';

  @override
  String get exitGuestMode => 'Exit Guest Mode';

  @override
  String get personalDetails => 'Personal Details';

  @override
  String get fullName => 'Full Name';

  @override
  String get phoneNumber => 'Phone Number';

  @override
  String get streetAddress => 'Street Address';

  @override
  String get postcode => 'Postcode';

  @override
  String get city => 'City';

  @override
  String get state => 'State';

  @override
  String get contactName => 'Contact Name';

  @override
  String get relationship => 'Relationship';

  @override
  String get dateOfBirth => 'Date of Birth';

  @override
  String get bloodGroup => 'Blood Group';

  @override
  String get specifyRareBlood => 'Specify Rare Blood Type';

  @override
  String get medicalConditions => 'Medical Conditions';

  @override
  String get medications => 'Medications';

  @override
  String get identityVerification => 'Identity Verification';

  @override
  String get takeSelfie => 'Take Selfie';

  @override
  String get completeSetup => 'Complete Setup';

  @override
  String get continueButton => 'Continue';

  @override
  String get back => 'Back';

  @override
  String get none => 'None';

  @override
  String get required => 'Required';

  @override
  String get medicalInfoGuide =>
      'Please provide accurate information for emergency responders.';

  @override
  String get selfieGuide =>
      'A clear photo of yourself helps responders identify you quickly.';

  @override
  String get analysisResults => 'ANALYSIS RESULTS';

  @override
  String get mostLikely => 'MOST LIKELY';

  @override
  String get editProfile => 'Edit Profile';

  @override
  String get supportAndFeedback => 'Support & Feedback';

  @override
  String get submitFeedback => 'Submit Feedback';

  @override
  String get reportBug => 'Report a Bug';

  @override
  String get points => 'Points';

  @override
  String get addUsername => 'Add Username';

  @override
  String get usernameAvailable => 'Username is available';

  @override
  String get usernameTaken => 'Username is already taken';

  @override
  String get feedbackSuccess => 'Thank you for your feedback!';

  @override
  String get bugReportSuccess => 'Bug reported successfully. Thank you!';

  @override
  String get weight => 'Weight';

  @override
  String get height => 'Height';
}
