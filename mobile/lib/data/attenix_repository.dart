import 'package:material_ui/material_ui.dart';
import '../l10n/app_strings.dart';
import '../models/attenix_models.dart';
import 'api_client.dart';

class AttenixController extends ChangeNotifier {
  final AttenixApiClient api = AttenixApiClient();

  AppLanguage language = AppLanguage.en;
  ThemeMode themeMode = ThemeMode.light;
  bool isOffline = false;
  bool isSignedIn = false;
  bool apiConnected = false;
  bool isSyncing = false;
  String apiStatusLabel = 'Demo cache · Tap Sync';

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
    if (isOffline) {
      apiStatusLabel = 'Offline mode (queued locally)';
    } else {
      apiStatusLabel = apiConnected ? 'Live · attenix.onrender.com' : 'Reconnecting...';
      refreshFromServer();
    }
    notifyListeners();
  }

  void selectPeriod(int period) {
    selectedPeriod = period;
    notifyListeners();
  }

  UserRole _parseRole(String raw) {
    switch (raw) {
      case 'student':
        return UserRole.student;
      case 'departmentCoordinator':
        return UserRole.departmentCoordinator;
      case 'departmentAdmin':
        return UserRole.departmentAdmin;
      case 'principal':
        return UserRole.principal;
      case 'superAdmin':
        return UserRole.superAdmin;
      default:
        return UserRole.faculty;
    }
  }

  AttendanceMark _parseMark(String raw) {
    switch (raw) {
      case 'present':
        return AttendanceMark.present;
      case 'absent':
        return AttendanceMark.absent;
      case 'late':
        return AttendanceMark.late;
      case 'od':
        return AttendanceMark.od;
      default:
        return AttendanceMark.unmarked;
    }
  }

  SubmissionState _parseSubmissionState(String raw) {
    switch (raw) {
      case 'draft':
        return SubmissionState.draft;
      case 'queuedOffline':
        return SubmissionState.queuedOffline;
      case 'syncing':
        return SubmissionState.syncing;
      case 'submitted':
        return SubmissionState.submitted;
      case 'locked':
        return SubmissionState.locked;
      case 'conflicted':
        return SubmissionState.conflicted;
      case 'rejected':
        return SubmissionState.rejected;
      default:
        return SubmissionState.notStarted;
    }
  }

  Future<void> signInWithCredentials(String identifier, String password, UserRole fallbackRole) async {
    signInAs(fallbackRole, identifier: identifier);
    if (isOffline) return;

    final res = await api.postJson('/auth/login', {
      'identifier': identifier.trim(),
      'password': password,
    });
    if (res != null && res['_statusCode'] == 200) {
      api.authToken = res['access_token'] as String?;
      final user = res['user'] as Map<String, dynamic>?;
      if (user != null) {
        userDisplayName = (user['full_name'] as String?) ?? userDisplayName;
        activeDepartment = (user['department'] as String?) ?? activeDepartment;
        final roles = (user['roles'] as List<dynamic>?)?.map((e) => _parseRole('$e')).toList();
        if (roles != null && roles.isNotEmpty) {
          authorizedRoles = roles;
        }
      }
      apiConnected = true;
      apiStatusLabel = 'Live · attenix.onrender.com';
      notifyListeners();
    }
    await refreshFromServer();
  }

  Future<bool> refreshFromServer() async {
    if (isOffline) return false;
    isSyncing = true;
    notifyListeners();
    final data = await api.getJson('/bootstrap');
    isSyncing = false;
    if (data == null || data['_statusCode'] != 200) {
      apiConnected = false;
      apiStatusLabel = 'Demo cache (server unreachable)';
      notifyListeners();
      return false;
    }

    try {
      final cal = data['calendar'] as Map<String, dynamic>?;
      if (cal != null) {
        todayDateLabel = (cal['college_date_label'] as String?) ?? todayDateLabel;
        currentDayOrder = (cal['current_day_order'] as int?) ?? currentDayOrder;
        workingSaturdayConfirmed = (cal['working_saturday_confirmed'] as bool?) ?? workingSaturdayConfirmed;
      }
      lastSyncLabel = (data['last_sync_label'] as String?) ?? lastSyncLabel;

      final deptsRaw = data['departments'] as List<dynamic>?;
      if (deptsRaw != null && deptsRaw.isNotEmpty) {
        departments = deptsRaw.map((e) {
          final m = e as Map<String, dynamic>;
          return DepartmentSummary(
            code: '${m['code']}',
            name: '${m['name']}',
            sections: (m['sections'] as int?) ?? 6,
            firstPeriodSubmitted: (m['first_period_submitted'] as int?) ?? 0,
            firstPeriodTotal: (m['first_period_total'] as int?) ?? 6,
            confirmedPresentPct: (m['confirmed_present_pct'] as int?) ?? 90,
            pendingRequests: (m['pending_requests'] as int?) ?? 0,
            isClosedToday: (m['is_closed_today'] as bool?) ?? false,
          );
        }).toList();
      }

      final sessRaw = data['sessions'] as List<dynamic>?;
      if (sessRaw != null && sessRaw.isNotEmpty) {
        sessions = sessRaw.map((e) {
          final m = e as Map<String, dynamic>;
          final rosterRaw = (m['roster'] as List<dynamic>?) ?? const [];
          final roster = rosterRaw.map((r) {
            final rm = r as Map<String, dynamic>;
            return StudentRosterItem(
              id: '${rm['id']}',
              regNo: '${rm['reg_no']}',
              name: '${rm['name']}',
              tamilName: '${rm['tamil_name'] ?? rm['name']}',
              section: '${rm['section']}',
              mark: _parseMark('${rm['mark'] ?? 'unmarked'}'),
              arrivalTime: rm['arrival_time'] as String?,
            );
          }).toList();
          final acceptedStr = m['first_accepted_utc'] as String?;
          return SessionModel(
            id: '${m['id']}',
            period: (m['period'] as int?) ?? 1,
            timeRange: '${m['time_range']}',
            startTime: '${m['start_time']}',
            classTitle: '${m['class_title']}',
            subject: '${m['subject']}',
            facultyName: '${m['faculty_name']}',
            room: '${m['room']}',
            department: '${m['department']}',
            sections: ((m['sections'] as List<dynamic>?) ?? const ['A']).map((s) => '$s').toList(),
            isCombined: (m['is_combined'] as bool?) ?? false,
            isSubstitute: (m['is_substitute'] as bool?) ?? false,
            isMandatory: (m['is_mandatory'] as bool?) ?? false,
            activityType: '${m['activity_type'] ?? 'Same as scheduled'}',
            topic: '${m['topic'] ?? ''}',
            remarks: '${m['remarks'] ?? ''}',
            changeReason: '${m['change_reason'] ?? ''}',
            submissionState: _parseSubmissionState('${m['submission_state'] ?? 'notStarted'}'),
            firstAcceptedUtc: acceptedStr != null ? DateTime.tryParse(acceptedStr)?.toUtc() : null,
            operationId: m['operation_id'] as String?,
            revision: (m['revision'] as int?) ?? 0,
            roster: roster,
          );
        }).toList();
      }

      final reqRaw = data['requests'] as List<dynamic>?;
      if (reqRaw != null) {
        requests = reqRaw.map((e) {
          final m = e as Map<String, dynamic>;
          return AttendanceRequest(
            id: '${m['id']}',
            type: '${m['type']}',
            date: '${m['date']}',
            periodLabel: '${m['period_label']}',
            applicantName: '${m['applicant_name']}',
            department: '${m['department']}',
            reason: '${m['reason']}',
            hasAttachment: (m['has_attachment'] as bool?) ?? false,
            status: '${m['status']}',
            decisionNote: '${m['decision_note'] ?? ''}',
            timeline: ((m['timeline'] as List<dynamic>?) ?? const []).map((t) => '$t').toList(),
          );
        }).toList();
      }

      final notifRaw = data['notifications'] as List<dynamic>?;
      if (notifRaw != null) {
        notifications = notifRaw.map((e) {
          final m = e as Map<String, dynamic>;
          return NotificationItem(
            id: '${m['id']}',
            title: '${m['title']}',
            body: '${m['body']}',
            timeLabel: '${m['time_label']}',
            isToday: (m['is_today'] as bool?) ?? true,
            unread: (m['unread'] as bool?) ?? false,
            tag: '${m['tag'] ?? 'Alert'}',
          );
        }).toList();
      }

      final auditRaw = data['audit_events'] as List<dynamic>?;
      if (auditRaw != null) {
        auditEvents = auditRaw.map((e) => '$e').toList();
      }

      apiConnected = true;
      apiStatusLabel = 'Live · attenix.onrender.com';
      notifyListeners();
      return true;
    } catch (_) {
      apiConnected = false;
      apiStatusLabel = 'Demo cache (parse fallback)';
      notifyListeners();
      return false;
    }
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
    api.authToken = null;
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
      if (!isOffline) {
        api.postJson('/notifications/$id/read', {});
      }
    }
  }

  void submitSession(SessionModel session, {bool detailsOnly = false}) {
    final opId = session.operationId ?? 'OP-${session.id}-${DateTime.now().millisecondsSinceEpoch}';
    if (isOffline) {
      session.operationId = opId;
      session.submissionState = SubmissionState.queuedOffline;
      queuedCount = sessions.where((e) => e.submissionState == SubmissionState.queuedOffline).length;
      auditEvents.insert(0, 'Offline sealed register ${session.classTitle} (${session.operationId})');
      notifyListeners();
      return;
    }

    // Optimistic local state while syncing to Render API; keep queued if network fails.
    session.operationId = opId;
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
    notifyListeners();

    final marksPayload = <String, dynamic>{};
    for (final st in session.roster) {
      marksPayload[st.id] = {
        'mark': st.mark.name,
        'arrival_time': st.arrivalTime,
      };
    }
    api.postJson('/sessions/${session.id}/submissions', {
      'operation_id': opId,
      'device_id': 'attenix-android',
      'details_only': detailsOnly,
      'topic': session.topic,
      'activity_type': session.activityType,
      'change_reason': session.changeReason,
      'marks': marksPayload,
    }).then((res) {
      if (res == null) {
        session.submissionState = SubmissionState.queuedOffline;
        queuedCount = sessions.where((e) => e.submissionState == SubmissionState.queuedOffline).length;
        apiConnected = false;
        apiStatusLabel = 'Queued offline (retry sync)';
      } else if (res['_statusCode'] == 409) {
        session.submissionState = SubmissionState.locked;
        apiConnected = true;
      } else {
        final acceptedStr = res['first_accepted_utc'] as String?;
        if (acceptedStr != null) {
          session.firstAcceptedUtc = DateTime.tryParse(acceptedStr)?.toUtc() ?? session.firstAcceptedUtc;
        }
        session.revision = (res['revision'] as int?) ?? session.revision;
        session.submissionState = SubmissionState.submitted;
        apiConnected = true;
        apiStatusLabel = 'Live · attenix.onrender.com';
      }
      notifyListeners();
    });
  }

  void syncQueuedRegisters() {
    if (isOffline) return;
    for (final sess in sessions) {
      if (sess.submissionState == SubmissionState.queuedOffline) {
        submitSession(sess);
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
    if (!isOffline) {
      api.postJson('/calendar/confirm-saturday', {});
    }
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
    if (!isOffline) {
      api.postJson('/requests', {
        'type': type,
        'date': date,
        'period_label': periodLabel,
        'applicant_name': userDisplayName,
        'department': activeDepartment,
        'reason': reason,
        'has_attachment': req.hasAttachment,
      });
    }
  }

  void withdrawRequest(String id) {
    final req = requests.firstWhere((r) => r.id == id);
    req.status = 'Withdrawn';
    req.timeline.add('Withdrawn by requester');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/requests/$id/withdraw', {});
    }
  }

  void reviewRequest(String id, String nextStatus, String note) {
    final req = requests.firstWhere((r) => r.id == id);
    req.status = nextStatus;
    req.decisionNote = note;
    req.timeline.add('$nextStatus by ${activeRole.shortCode}: $note');
    auditEvents.insert(0, 'Request $id -> $nextStatus by ${activeRole.shortCode}');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/requests/$id/decision', {
        'status': nextStatus,
        'note': note,
        'actor': activeRole.shortCode,
      });
    }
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
      for (int i = 1; i <= 45; i++) {
        final pair = tamilNames[(i - 1) % tamilNames.length];
        list.add(StudentRosterItem(
          id: 'III-BCA-A-$i',
          regNo: '23BCA${i.toString().padLeft(3, '0')}',
          name: i <= tamilNames.length ? pair.$1 : '${pair.$1} $i',
          tamilName: pair.$2,
          section: 'A',
        ));
      }
      for (int i = 1; i <= 40; i++) {
        final pair = tamilNames[(i + 5) % tamilNames.length];
        list.add(StudentRosterItem(
          id: 'III-BCA-B-$i',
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
          id: '$prefix-$sec-$idx',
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
        roster: buildSingleRoster('II-BCA', 'A', 42),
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
        roster: buildSingleRoster('I-CS', 'A', 38),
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
        roster: buildSingleRoster('III-BCA', 'A', 45),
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
        roster: buildSingleRoster('II-CS', 'B', 40),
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
