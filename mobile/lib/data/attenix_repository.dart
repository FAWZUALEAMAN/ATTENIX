import 'package:material_ui/material_ui.dart';
import '../l10n/app_strings.dart';
import '../models/attenix_models.dart';

class AttenixController extends ChangeNotifier {
  AppLanguage language = AppLanguage.en;
  ThemeMode themeMode = ThemeMode.light;
  bool isOffline = false;
  bool isSignedIn = false;
  UserRole activeRole = UserRole.faculty;
  List<UserRole> authorizedRoles = [
    UserRole.faculty,
    UserRole.departmentCoordinator,
    UserRole.departmentAdmin,
    UserRole.principal,
    UserRole.student,
    UserRole.superAdmin,
  ];
  String userDisplayName = 'Dr. Kavitha Sundaram';
  String activeDepartment = 'BCA';
  int currentDayOrder = 4; // Day Order IV
  int selectedPeriod = 2; // Period II raised by default
  String todayDateLabel = 'Tue, 29 Dec 2026';
  String lastSyncLabel = '09:12 AM IST';
  bool workingSaturdayConfirmed = false;
  int queuedCount = 0;

  late List<SessionModel> sessions;
  late List<AttendanceRequest> requests;
  late List<NotificationItem> notifications;
  late List<SubjectCoverage> studentSubjects;
  late List<DepartmentSummary> departments;
  late List<String> auditEvents;

  AttenixController() {
    _seed();
  }

  AppStrings get s => AppStrings(language);

  void toggleLanguage() {
    language = language == AppLanguage.en ? AppLanguage.ta : AppLanguage.en;
    notifyListeners();
  }

  void toggleTheme() {
    themeMode = themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  void toggleOffline() {
    isOffline = !isOffline;
    notifyListeners();
  }

  void selectPeriod(int period) {
    selectedPeriod = period;
    notifyListeners();
  }

  void signInAs(UserRole role, {String? identifier}) {
    activeRole = role;
    isSignedIn = true;
    switch (role) {
      case UserRole.faculty:
        userDisplayName = 'Dr. Kavitha Sundaram';
        activeDepartment = 'BCA';
        break;
      case UserRole.student:
        userDisplayName = 'Arjun Karthik (23BCA014)';
        activeDepartment = 'BCA';
        break;
      case UserRole.departmentCoordinator:
        userDisplayName = 'Prof. Meena Ramesh';
        activeDepartment = 'BCA';
        break;
      case UserRole.departmentAdmin:
        userDisplayName = 'Dr. Senthil Kumar (HOD)';
        activeDepartment = 'BCA';
        break;
      case UserRole.principal:
        userDisplayName = 'Dr. Lakshmi Narayanan';
        activeDepartment = 'All Departments';
        break;
      case UserRole.superAdmin:
        userDisplayName = 'System Administrator';
        activeDepartment = 'Platform Ops';
        break;
    }
    if (identifier != null && identifier.trim().isNotEmpty) {
      auditEvents.insert(0, 'Signed in as ${role.shortCode} ($identifier)');
    }
    notifyListeners();
  }

  void switchRole(UserRole role) {
    activeRole = role;
    signInAs(role);
  }

  void signOut() {
    isSignedIn = false;
    notifyListeners();
  }

  SessionModel get activeSession =>
      sessions.firstWhere((e) => e.period == selectedPeriod, orElse: () => sessions.first);

  int get pendingFirstPeriodCount => sessions
      .where((e) => e.isMandatory && e.submissionState != SubmissionState.submitted && e.submissionState != SubmissionState.locked)
      .length;

  int get unreadNotificationCount => notifications.where((n) => n.unread).length;

  void markNotificationRead(String id) {
    final idx = notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      notifications[idx].unread = false;
      notifyListeners();
    }
  }

  void submitSession(SessionModel session, {bool detailsOnly = false}) {
    final opId = 'OP-${session.id}-${DateTime.now().millisecondsSinceEpoch}';
    if (isOffline) {
      session.operationId ??= opId;
      session.submissionState = SubmissionState.queuedOffline;
      queuedCount = sessions.where((e) => e.submissionState == SubmissionState.queuedOffline).length;
      auditEvents.insert(0, 'Offline sealed register ${session.classTitle} (${session.operationId})');
    } else {
      session.operationId ??= opId;
      // Preserve first server acceptance timestamp so editing never resets the 300s timer.
      session.firstAcceptedUtc ??= DateTime.now().toUtc();
      session.revision += 1;
      session.submissionState = SubmissionState.submitted;
      lastSyncLabel = _formatNowIst();
      queuedCount = sessions.where((e) => e.submissionState == SubmissionState.queuedOffline).length;
      auditEvents.insert(
        0,
        detailsOnly
            ? 'Session details saved for P${session.period} ${session.classTitle} (rev ${session.revision})'
            : 'Submitted P${session.period} ${session.classTitle} (rev ${session.revision}, ${session.presentCount}P/${session.absentCount}A/${session.lateCount}L)',
      );
    }
    notifyListeners();
  }

  void syncQueuedRegisters() {
    if (isOffline) return;
    for (final sess in sessions) {
      if (sess.submissionState == SubmissionState.queuedOffline) {
        sess.firstAcceptedUtc ??= DateTime.now().toUtc();
        sess.revision += 1;
        sess.submissionState = SubmissionState.submitted;
        auditEvents.insert(0, 'Synced queued register ${sess.classTitle} (${sess.operationId})');
      }
    }
    queuedCount = 0;
    lastSyncLabel = _formatNowIst();
    notifyListeners();
  }

  void saveDraft(SessionModel session) {
    if (session.submissionState == SubmissionState.notStarted) {
      session.submissionState = SubmissionState.draft;
      notifyListeners();
    }
  }

  void confirmWorkingSaturday() {
    workingSaturdayConfirmed = true;
    auditEvents.insert(0, 'Principal confirmed working Saturday (advances Day Order V -> VI once; Monday -> I)');
    notifications.insert(
      0,
      NotificationItem(
        id: 'N-SAT-${DateTime.now().millisecondsSinceEpoch}',
        title: 'Working Saturday confirmed',
        body: 'Common calendar updated: Saturday Day Order VI, next Monday Day Order I.',
        timeLabel: 'Just now',
        isToday: true,
        tag: 'Calendar',
      ),
    );
    notifyListeners();
  }

  void submitStudentRequest({
    required String type,
    required String date,
    required String periodLabel,
    required String reason,
  }) {
    final req = AttendanceRequest(
      id: 'REQ-${requests.length + 101}',
      type: type,
      date: date,
      periodLabel: periodLabel,
      applicantName: userDisplayName,
      department: activeDepartment,
      reason: reason,
      hasAttachment: type == 'Medical Leave' || type == 'On-Duty (OD)',
      status: 'Pending DC',
      timeline: ['Submitted on $date · Waiting DC verification'],
    );
    requests.insert(0, req);
    auditEvents.insert(0, 'Request ${req.id} ($type) submitted by $userDisplayName');
    notifyListeners();
  }

  void withdrawRequest(String id) {
    final req = requests.firstWhere((r) => r.id == id);
    req.status = 'Withdrawn';
    req.timeline.add('Withdrawn by requester');
    notifyListeners();
  }

  void reviewRequest(String id, String nextStatus, String note) {
    final req = requests.firstWhere((r) => r.id == id);
    req.status = nextStatus;
    req.decisionNote = note;
    req.timeline.add('$nextStatus by ${activeRole.shortCode}: $note');
    auditEvents.insert(0, 'Request $id -> $nextStatus by ${activeRole.shortCode}');
    notifyListeners();
  }

  String _formatNowIst() {
    final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final h = ist.hour > 12 ? ist.hour - 12 : (ist.hour == 0 ? 12 : ist.hour);
    final m = ist.minute.toString().padLeft(2, '0');
    final ampm = ist.hour >= 12 ? 'PM' : 'AM';
    return '${h.toString().padLeft(2, '0')}:$m $ampm IST';
  }

  void _seed() {
    final tamilNames = [
      ('Arjun Karthik', 'அர்ஜுன் கார்த்திக்'),
      ('Divya Bharathi', 'திவ்யா பாரதி'),
      ('Surya Prakash', 'சூர்யா பிரகாஷ்'),
      ('Keerthana Devi', 'கீர்த்தனா தேவி'),
      ('Vigneshwaran S', 'விக்னேஸ்வரன் ச'),
      ('Nandhini R', 'நந்தினி ரா'),
      ('Harish Kumar', 'ஹரிஷ் குமார்'),
      ('Priyadharshini M', 'பிரியதர்ஷினி மு'),
      ('Karthikeyan P', 'கார்த்திகேயன் பி'),
      ('Aishwarya V', 'ஐஸ்வர்யா வெ'),
      ('Dinesh Babu', 'தினேஷ் பாபு'),
      ('Monisha K', 'மோனிஷா க'),
      ('Sanjay Raj', 'சஞ்சய் ராஜ்'),
      ('Pavithra N', 'பவித்ரா ந'),
      ('Balaji G', 'பாலாஜி கோ'),
      ('Revathi S', 'ரேவதி சு'),
      ('Praveen Kumar', 'பிரவீன் குமார்'),
      ('Swathi L', 'ஸ்வாதி ல'),
      ('Gokulnath T', 'கோகுல்நாத் த'),
      ('Janani M', 'ஜனனி ம'),
    ];

    List<StudentRosterItem> buildMergedRoster() {
      final list = <StudentRosterItem>[];
      // Section A: 45 students
      for (int i = 1; i <= 45; i++) {
        final pair = tamilNames[(i - 1) % tamilNames.length];
        list.add(StudentRosterItem(
          id: 'A-$i',
          regNo: '23BCA${i.toString().padLeft(3, '0')}',
          name: i <= tamilNames.length ? pair.$1 : '${pair.$1} $i',
          tamilName: pair.$2,
          section: 'A',
        ));
      }
      // Section B: 40 students
      for (int i = 1; i <= 40; i++) {
        final pair = tamilNames[(i + 5) % tamilNames.length];
        list.add(StudentRosterItem(
          id: 'B-$i',
          regNo: '23BCB${i.toString().padLeft(3, '0')}',
          name: i <= tamilNames.length ? pair.$1 : '${pair.$1} $i',
          tamilName: pair.$2,
          section: 'B',
        ));
      }
      return list;
    }

    List<StudentRosterItem> buildSingleRoster(String prefix, String sec, int count) {
      return List.generate(count, (i) {
        final idx = i + 1;
        final pair = tamilNames[i % tamilNames.length];
        return StudentRosterItem(
          id: '$prefix-$idx',
          regNo: '24$prefix${idx.toString().padLeft(3, '0')}',
          name: idx <= tamilNames.length ? pair.$1 : '${pair.$1} $idx',
          tamilName: pair.$2,
          section: sec,
        );
      });
    }

    sessions = [
      SessionModel(
        id: 'S-DO4-P1',
        period: 1,
        timeRange: '09:00 – 09:50',
        startTime: '09:00 AM',
        classTitle: 'II BCA · A',
        subject: 'Data Structures',
        facultyName: 'Dr. Kavitha Sundaram',
        room: 'Room 204',
        isMandatory: true,
        department: 'BCA',
        sections: ['A'],
        roster: buildSingleRoster('BCA', 'A', 42),
        submissionState: SubmissionState.notStarted,
      ),
      SessionModel(
        id: 'S-DO4-P2',
        period: 2,
        timeRange: '09:55 – 10:45',
        startTime: '09:55 AM',
        classTitle: 'III BCA · A + B',
        subject: 'Machine Learning',
        facultyName: 'Dr. Kavitha Sundaram',
        room: 'Seminar Hall',
        isCombined: true,
        department: 'BCA',
        sections: ['A', 'B'],
        roster: buildMergedRoster(),
        topic: 'Decision Trees & Entropy',
        submissionState: SubmissionState.notStarted,
      ),
      SessionModel(
        id: 'S-DO4-P3',
        period: 3,
        timeRange: '11:00 – 11:50',
        startTime: '11:00 AM',
        classTitle: 'I CS · A',
        subject: 'Discrete Mathematics',
        facultyName: 'Prof. Arunachalam V',
        room: 'Lab 2',
        isSubstitute: true,
        department: 'CS',
        sections: ['A'],
        roster: buildSingleRoster('CS', 'A', 38),
        submissionState: SubmissionState.notStarted,
      ),
      SessionModel(
        id: 'S-DO4-P4',
        period: 4,
        timeRange: '12:00 – 12:50',
        startTime: '12:00 PM',
        classTitle: 'III BCA · A',
        subject: 'Cloud Computing Lab',
        facultyName: 'Dr. Kavitha Sundaram',
        room: 'Cloud Lab',
        department: 'BCA',
        sections: ['A'],
        roster: buildSingleRoster('BCA', 'A', 45),
        submissionState: SubmissionState.notStarted,
      ),
      SessionModel(
        id: 'S-DO4-P5',
        period: 5,
        timeRange: '02:00 – 02:50',
        startTime: '02:00 PM',
        classTitle: 'II CS · B',
        subject: 'Placement & Soft Skills',
        facultyName: 'Dr. Kavitha Sundaram',
        room: 'Auditorium',
        department: 'CS',
        sections: ['B'],
        activityType: 'Placement',
        roster: buildSingleRoster('CS', 'B', 40),
        submissionState: SubmissionState.notStarted,
      ),
    ];

    requests = [
      AttendanceRequest(
        id: 'REQ-101',
        type: 'Attendance Correction',
        date: '26 Dec 2026',
        periodLabel: 'Period III · Machine Learning',
        applicantName: 'Arjun Karthik (23BCA014)',
        department: 'BCA',
        reason: 'Was marked absent during seminar roll call while presenting project demo.',
        hasAttachment: true,
        status: 'Pending DC',
        timeline: ['Submitted 26 Dec 02:14 PM · Waiting DC verification'],
      ),
      AttendanceRequest(
        id: 'REQ-102',
        type: 'On-Duty (OD)',
        date: '22 Dec 2026',
        periodLabel: 'Full Day (I–V)',
        applicantName: 'Divya Bharathi (23BCA008)',
        department: 'BCA',
        reason: 'Inter-collegiate Hackathon participation at Anna University.',
        hasAttachment: true,
        status: 'Verified (Pending DA)',
        timeline: [
          'Submitted 21 Dec 11:00 AM',
          'DC verified certificate 22 Dec 09:30 AM · Waiting HOD approval',
        ],
      ),
      AttendanceRequest(
        id: 'REQ-103',
        type: 'Late Exemption',
        date: '19 Dec 2026',
        periodLabel: 'Morning Arrival (09:34 AM)',
        applicantName: 'Surya Prakash (23BCA021)',
        department: 'BCA',
        reason: 'College bus route #4 delayed due to roadblock near Guindy.',
        hasAttachment: false,
        status: 'Approved',
        decisionNote: 'Transport office confirmed 15-min bus delay.',
        timeline: [
          'Submitted 19 Dec 10:15 AM',
          'DC verified delay log',
          'HOD approved exemption · Late triple count recalculated',
        ],
      ),
    ];

    notifications = [
      NotificationItem(
        id: 'N1',
        title: 'Pending Period I register',
        body: 'II BCA · A (Data Structures) requires mandatory daily submission.',
        timeLabel: '09:50 AM',
        isToday: true,
        unread: true,
        tag: 'Mandatory',
      ),
      NotificationItem(
        id: 'N2',
        title: 'Substitute session assigned',
        body: 'Period III · I CS · A Discrete Mathematics in Lab 2.',
        timeLabel: '08:40 AM',
        isToday: true,
        unread: true,
        tag: 'Substitute',
      ),
      NotificationItem(
        id: 'N3',
        title: 'Working Saturday confirmation needed',
        body: 'Principal confirmation advances common Day Order V → VI once.',
        timeLabel: 'Yesterday',
        isToday: false,
        unread: false,
        tag: 'Calendar',
      ),
    ];

    studentSubjects = const [
      SubjectCoverage(code: 'BCA301', name: 'Machine Learning', attended: 27, recorded: 30, conducted: 38),
      SubjectCoverage(code: 'BCA302', name: 'Cloud Computing', attended: 25, recorded: 28, conducted: 30),
      SubjectCoverage(code: 'BCA303', name: 'Compiler Design', attended: 22, recorded: 24, conducted: 26),
      SubjectCoverage(code: 'BCA304', name: 'Tamil (தமிழ்)', attended: 18, recorded: 18, conducted: 20),
      SubjectCoverage(code: 'BCA305', name: 'Statistics', attended: 16, recorded: 20, conducted: 24),
    ];

    departments = const [
      DepartmentSummary(
        code: 'BCA',
        name: 'Computer Applications (BCA)',
        sections: 6,
        firstPeriodSubmitted: 4,
        firstPeriodTotal: 6,
        confirmedPresentPct: 89,
        pendingRequests: 5,
      ),
      DepartmentSummary(
        code: 'CS',
        name: 'Computer Science (CS)',
        sections: 6,
        firstPeriodSubmitted: 6,
        firstPeriodTotal: 6,
        confirmedPresentPct: 92,
        pendingRequests: 2,
      ),
    ];

    auditEvents = [
      '09:12 AM · Calendar check: Day Order IV active (Asia/Kolkata)',
      '09:00 AM · Period I register opened for II BCA · A',
      'Yesterday · Restore test verified in isolation (120 registers, 14 attachments)',
      'Yesterday · External teacher access denied for unrelated section II-CS-B (logged)',
    ];
  }
}
