enum AppLanguage { en, ta }

class AppStrings {
  final AppLanguage lang;
  const AppStrings(this.lang);

  bool get isTamil => lang == AppLanguage.ta;

  String get appName => 'ATTENIX';
  String get institutionName => isTamil
      ? 'கல்லூரி வருகை மேலாண்மை அமைப்பு'
      : 'Single-College Attendance System';
  String get signInTitle => isTamil ? 'உள்நுழைக' : 'Sign in to ATTENIX';
  String get identifierHint => isTamil
      ? 'மின்னஞ்சல் அல்லது நிறுவன அடையாள எண்'
      : 'Email or Institutional ID';
  String get passwordHint => isTamil ? 'கடவுச்சொல்' : 'Password';
  String get forgotPassword => isTamil ? 'கடவுச்சொல்லை மறந்தீர்களா?' : 'Forgot password?';
  String get signIn => isTamil ? 'உள்நுழைக' : 'Sign in';
  String get noPublicReg => isTamil
      ? 'பொதுப் பதிவு இல்லை. கணக்குகளைத் துறை நிர்வாகி உருவாக்குவார்.'
      : 'No public registration. Accounts are provisioned by your department.';
  String get quickDemo => isTamil ? 'மாதிரிப் பாத்திரம் தேர்வு' : 'Demo role sign-in (fictional data)';

  // Navigation Labels
  String get navToday => isTamil ? 'இன்று' : 'Today';
  String get navHome => isTamil ? 'முகப்பு' : 'Home';
  String get navClasses => isTamil ? 'வகுப்புகள்' : 'Classes';
  String get navDiary => isTamil ? 'குறிப்பேடு' : 'Diary';
  String get navReports => isTamil ? 'அறிக்கைகள்' : 'Reports';
  String get navProfile => isTamil ? 'சுயவிவரம்' : 'Profile';
  String get navAttendance => isTamil ? 'வருகை' : 'Attendance';
  String get navAcademics => isTamil ? 'கல்வி' : 'Academics';
  String get navRequests => isTamil ? 'விண்ணப்பம்' : 'Requests';
  String get navOverview => isTamil ? 'மேலோட்டம்' : 'Overview';
  String get navCalendar => isTamil ? 'நாட்காட்டி' : 'Calendar';
  String get navReviews => isTamil ? 'ஆய்வு' : 'Reviews';
  String get navDepartments => isTamil ? 'துறைகள்' : 'Departments';
  String get navMore => isTamil ? 'மேலும்' : 'More';
  String get navSystem => isTamil ? 'அமைப்பு' : 'System';
  String get navAccounts => isTamil ? 'கணக்குகள்' : 'Accounts';
  String get navJobs => isTamil ? 'பணிகள்' : 'Jobs';
  String get navAudit => isTamil ? 'தணிக்கை' : 'Audit';
  String get navSettings => isTamil ? 'அமைவு' : 'Settings';

  // Common Labels
  String get dayOrder => isTamil ? 'நாள் வரிசை' : 'Day Order';
  String get period => isTamil ? 'வேளை' : 'Period';
  String get takeAttendance => isTamil ? 'வருகை பதிவு செய்' : 'Take attendance';
  String get resumeDraft => isTamil ? 'வரைவைத் தொடர்க' : 'Resume draft';
  String get viewQueued => isTamil ? 'வரிசைப் பதிவைக் காண்க' : 'View queued register';
  String get viewSubmitted => isTamil ? 'சமர்ப்பித்த பதிவைக் காண்க' : 'View submitted register';
  String get markAllPresent => isTamil ? 'அனைவரையும் வந்ததாகக் குறி' : 'Mark all present';
  String get saveSessionOnly => isTamil ? 'வகுப்பு விவரம் மட்டும் சேமி' : 'Save session details only';
  String get submitRegister => isTamil ? 'பதிவைச் சமர்ப்பிக்கவும்' : 'Submit register';
  String get reviewSubmit => isTamil ? 'சரிபார்த்துச் சமர்ப்பிக்கவும்' : 'Review & submit';
  String get requestCorrection => isTamil ? 'திருத்தம் கோருக' : 'Request correction';
  String get editSubmission => isTamil ? 'திருத்துக' : 'Edit submission';
  String get undo => isTamil ? 'செயல்தவிர்' : 'Undo';
  String get cancel => isTamil ? 'ரத்து செய்' : 'Cancel';
  String get confirm => isTamil ? 'உறுதி செய்' : 'Confirm';
  String get offlineBanner => isTamil
      ? 'சாதனத்தில் சேமிக்கப்பட்டது · ஒத்திசைவுக்குக் காத்திருக்கிறது'
      : 'Saved on device · Waiting to sync';
  String get present => isTamil ? 'வருக' : 'Present';
  String get absent => isTamil ? 'வரவில்லை' : 'Absent';
  String get late => isTamil ? 'தாமதம்' : 'Late';
  String get od => isTamil ? 'பணி நிமித்தம் (OD)' : 'OD';
  String get unmarked => isTamil ? 'குறிக்கப்படவில்லை' : 'Unmarked';
  String get students => isTamil ? 'மாணவர்கள்' : 'students';
  String get howCalculated => isTamil ? 'இது எவ்வாறு கணக்கிடப்படுகிறது?' : 'How is this calculated?';
  String get effectiveAttendance => isTamil ? 'நிகர வருகை' : 'Effective';
  String get physicalAttendance => isTamil ? 'நேரடி வருகை' : 'Physical';
  String get pendingPeriodI => isTamil ? 'முதல் வேளை பதிவு நிலுவையில் உள்ளது' : 'Pending first-period register';
  String get upcomingClasses => isTamil ? 'அடுத்த வகுப்புகள்' : 'Upcoming classes';
  String get substitute => isTamil ? 'மாற்று ஆசிரியர்' : 'Substitute';
  String get language => isTamil ? 'மொழி' : 'Language';
  String get theme => isTamil ? 'தோற்றம்' : 'Theme';
  String get logout => isTamil ? 'வெளியேறுக' : 'Log out';
  String get notifications => isTamil ? 'அறிவிப்புகள்' : 'Notifications';
  String get refLegend => isTamil
      ? '* முதல் வேளைக் குறிப்பு மட்டும் (மதிப்பீட்டில் சேர்க்கப்படாது)'
      : '* First-period reference only';
  String get policyBanner => isTamil
      ? 'நிறுவன ஒப்புதலுக்குக் காத்திருக்கும் முன்மொழியப்பட்ட விதிகள். குறைந்தபட்ச வருகை எச்சரிக்கைகள் நிறுத்தப்பட்டுள்ளன.'
      : 'Proposed policies pending institutional approval. Shortage alerts & predictions are disabled.';
}
