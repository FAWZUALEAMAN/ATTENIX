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
  late List<ManagedAccount> accounts;
  late List<StudentRosterItem> allStudents;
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

  Future<String?> signInWithCredentials(String identifier, String password, UserRole fallbackRole) async {
    final trimmedId = identifier.trim();
    if (trimmedId.isEmpty || password.isEmpty) {
      return 'Please enter both username and password.';
    }
    if (isOffline) {
      return 'Connect to the internet to verify your account credentials.';
    }

    final res = await api.postJson('/auth/login', {
      'identifier': trimmedId,
      'password': password,
    });
    if (res == null) {
      apiConnected = false;
      apiStatusLabel = 'Server unreachable';
      notifyListeners();
      return 'Could not reach server. Please try again.';
    }
    if (res['_statusCode'] == 401) {
      return (res['message'] as String?) ?? 'Invalid username or password.';
    }
    if (res['_statusCode'] != 200) {
      return (res['message'] as String?) ?? 'Sign-in failed (${res['_statusCode']}).';
    }

    api.authToken = res['access_token'] as String?;
    final user = res['user'] as Map<String, dynamic>?;
    if (user != null) {
      userDisplayName = (user['full_name'] as String?) ?? trimmedId;
      activeDepartment = (user['department'] as String?) ?? 'Platform Ops';
      final roles = (user['roles'] as List<dynamic>?)?.map((e) => _parseRole('$e')).toList();
      if (roles != null && roles.isNotEmpty) {
        authorizedRoles = roles;
        activeRole = _parseRole('${user['active_role'] ?? roles.first.name}');
      } else {
        authorizedRoles = [fallbackRole];
        activeRole = fallbackRole;
      }
    }
    isSignedIn = true;
    apiConnected = true;
    apiStatusLabel = 'Live · attenix.onrender.com';
    notifyListeners();
    await refreshFromServer();
    return null;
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
            programmeName: '${m['programme_name'] ?? m['name']}',
            degreeType: '${m['degree_type'] ?? 'UG'}',
            courseDuration: '${m['course_duration'] ?? '3 Years'}',
            numSemesters: (m['num_semesters'] as int?) ?? 6,
            sections: (m['sections'] as int?) ?? 6,
            departmentEmail: '${m['department_email'] ?? ''}',
            assignedHod: '${m['assigned_hod'] ?? ''}',
            firstPeriodSubmitted: (m['first_period_submitted'] as int?) ?? 0,
            firstPeriodTotal: (m['first_period_total'] as int?) ?? 6,
            confirmedPresentPct: (m['confirmed_present_pct'] as int?) ?? 90,
            pendingRequests: (m['pending_requests'] as int?) ?? 0,
            isClosedToday: (m['is_closed_today'] as bool?) ?? false,
          );
        }).toList();
      }

      final usersRaw = data['users'] as List<dynamic>?;
      if (usersRaw != null && usersRaw.isNotEmpty) {
        accounts = usersRaw.map((e) {
          final m = e as Map<String, dynamic>;
          return ManagedAccount(
            id: (m['id'] as int?) ?? 0,
            employeeId: '${m['employee_id'] ?? ''}',
            identifier: '${m['identifier']}',
            fullName: '${m['full_name']}',
            tamilName: '${m['tamil_name'] ?? ''}',
            designation: '${m['designation'] ?? 'Assistant Professor'}',
            mobileNumber: '${m['mobile_number'] ?? ''}',
            dateOfJoining: '${m['date_of_joining'] ?? ''}',
            employmentStatus: '${m['employment_status'] ?? 'Permanent'}',
            approvalStatus: '${m['approval_status'] ?? 'Approved'}',
            roles: ((m['roles'] as List<dynamic>?) ?? ['${m['active_role'] ?? 'faculty'}']).map((r) => '$r').toList(),
            activeRole: '${m['active_role'] ?? 'faculty'}',
            department: '${m['department'] ?? 'BCA'}',
            isActive: (m['is_active'] as bool?) ?? true,
          );
        }).toList();
      }

      final studentsRaw = data['students'] as List<dynamic>?;
      if (studentsRaw != null && studentsRaw.isNotEmpty) {
        allStudents = studentsRaw.map((e) {
          final m = e as Map<String, dynamic>;
          return StudentRosterItem(
            id: '${m['id']}',
            regNo: '${m['reg_no']}',
            rollNumber: '${m['roll_number'] ?? ''}',
            name: '${m['name']}',
            tamilName: '${m['tamil_name'] ?? m['name']}',
            department: '${m['department'] ?? 'BCA'}',
            year: '${m['year'] ?? 'III'}',
            section: '${m['section'] ?? 'A'}',
            dob: '${m['dob'] ?? ''}',
            email: '${m['email'] ?? ''}',
            mobile: '${m['mobile'] ?? ''}',
            admissionYear: '${m['admission_year'] ?? '2024'}',
            academicYear: '${m['academic_year'] ?? '2026-2027'}',
            currentSemester: (m['current_semester'] as int?) ?? 5,
            effectiveAdmissionDate: '${m['effective_admission_date'] ?? ''}',
            studentStatus: '${m['student_status'] ?? 'Active'}',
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

  void updateRequest(String id, {required String type, required String reason}) {
    final req = requests.firstWhere((r) => r.id == id);
    req.type = type;
    req.reason = reason;
    req.timeline.add('Edited on ${_formatNowIst()}');
    auditEvents.insert(0, 'Edited request $id');
    notifyListeners();
    if (!isOffline) {
      api.patchJson('/requests/$id', {'type': type, 'reason': reason});
    }
  }

  void deleteRequest(String id) {
    requests.removeWhere((r) => r.id == id);
    auditEvents.insert(0, 'Deleted request $id');
    notifyListeners();
    if (!isOffline) {
      api.deleteJson('/requests/$id');
    }
  }

  void updateProfileName(String fullName) {
    userDisplayName = fullName.trim();
    auditEvents.insert(0, 'Updated profile display name to $userDisplayName');
    notifyListeners();
    if (!isOffline) {
      api.patchJson('/me', {'full_name': userDisplayName});
    }
  }

  // ── Departments CRUD ──
  void addDepartment(DepartmentSummary dept) {
    departments.add(dept);
    auditEvents.insert(0, 'Created department ${dept.code} (${dept.name}, ${dept.degreeType})');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/departments', {
        'actor_role': activeRole.name,
        'code': dept.code,
        'name': dept.name,
        'programme_name': dept.programmeName,
        'degree_type': dept.degreeType,
        'course_duration': dept.courseDuration,
        'num_semesters': dept.numSemesters,
        'sections': dept.sections,
        'department_email': dept.departmentEmail,
        'assigned_hod': dept.assignedHod,
        'first_period_total': dept.firstPeriodTotal,
      });
    }
  }

  void updateDepartment(DepartmentSummary dept) {
    auditEvents.insert(0, 'Updated department ${dept.code}');
    notifyListeners();
    if (!isOffline) {
      api.patchJson('/departments/${dept.code}', {
        'name': dept.name,
        'programme_name': dept.programmeName,
        'degree_type': dept.degreeType,
        'course_duration': dept.courseDuration,
        'num_semesters': dept.numSemesters,
        'sections': dept.sections,
        'department_email': dept.departmentEmail,
        'assigned_hod': dept.assignedHod,
        'is_closed_today': dept.isClosedToday,
      });
    }
  }

  void deleteDepartment(String code) {
    departments.removeWhere((d) => d.code == code);
    auditEvents.insert(0, 'Deleted department $code');
    notifyListeners();
    if (!isOffline) {
      api.deleteJson('/departments/$code');
    }
  }

  // ── Faculty / Accounts CRUD & Appointment ──
  void addAccount(ManagedAccount acc) {
    acc.id = accounts.isEmpty ? 1 : (accounts.map((a) => a.id).reduce((a, b) => a > b ? a : b) + 1);
    if (activeRole == UserRole.departmentCoordinator && acc.activeRole == 'faculty') {
      acc.approvalStatus = 'Pending HOD Approval';
      acc.isActive = false;
    }
    accounts.add(acc);
    auditEvents.insert(0, 'Created ${acc.activeRole} account ${acc.fullName} (${acc.approvalStatus})');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/users', {
        'actor_role': activeRole.name,
        'employee_id': acc.employeeId,
        'identifier': acc.identifier,
        'full_name': acc.fullName,
        'designation': acc.designation,
        'mobile_number': acc.mobileNumber,
        'date_of_joining': acc.dateOfJoining,
        'employment_status': acc.employmentStatus,
        'active_role': acc.activeRole,
        'department': acc.department,
      });
    }
  }

  void updateAccount(ManagedAccount acc) {
    auditEvents.insert(0, 'Updated account ${acc.fullName} (${acc.activeRole})');
    notifyListeners();
    if (!isOffline) {
      api.patchJson('/users/${acc.id}', {
        'employee_id': acc.employeeId,
        'full_name': acc.fullName,
        'designation': acc.designation,
        'mobile_number': acc.mobileNumber,
        'date_of_joining': acc.dateOfJoining,
        'employment_status': acc.employmentStatus,
        'approval_status': acc.approvalStatus,
        'active_role': acc.activeRole,
        'department': acc.department,
        'is_active': acc.isActive,
      });
    }
  }

  void appointRoleToExisting(ManagedAccount acc, String targetRole) {
    final roleSet = acc.roles.toSet();
    if (targetRole == 'departmentAdmin' || targetRole == 'departmentCoordinator') {
      roleSet.add('faculty');
    }
    roleSet.add(targetRole);
    acc.roles = roleSet.toList()..sort();
    acc.activeRole = targetRole;
    acc.isActive = true;
    acc.approvalStatus = 'Approved';
    if (targetRole == 'departmentAdmin') {
      for (final d in departments) {
        if (d.code == acc.department) d.assignedHod = acc.fullName;
      }
    }
    auditEvents.insert(0, 'Appointed ${acc.fullName} as ${acc.displayRoles} (existing account reused)');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/users/appoint', {
        'actor_role': activeRole.name,
        'user_id': acc.id,
        'target_role': targetRole,
      });
    }
  }

  void revokeRoleFromAccount(ManagedAccount acc, String roleToRemove) {
    final roleSet = acc.roles.toSet()
      ..remove(roleToRemove)
      ..add('faculty');
    acc.roles = roleSet.toList()..sort();
    acc.activeRole = 'faculty';
    acc.isActive = true;
    if (roleToRemove == 'departmentAdmin') {
      for (final d in departments) {
        if (d.code == acc.department && d.assignedHod == acc.fullName) {
          d.assignedHod = '';
        }
      }
    }
    auditEvents.insert(0, 'Removed $roleToRemove from ${acc.fullName}; retained Faculty account');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/users/${acc.id}/revoke-role', {
        'actor_role': activeRole.name,
        'role': roleToRemove,
      });
    }
  }

  void disableAccount(ManagedAccount acc) {
    acc.isActive = false;
    auditEvents.insert(0, 'Disabled account ${acc.fullName} (${acc.activeRole}) by ${activeRole.shortCode}');
    notifyListeners();
    if (!isOffline) {
      api.deleteJson('/users/${acc.id}?actor_role=${activeRole.name}');
    }
  }

  // ── Students CRUD & Bulk Upload ──
  void addStudent(StudentRosterItem st) {
    allStudents.insert(0, st);
    auditEvents.insert(0, 'Enrolled student ${st.regNo} (${st.name}) in ${st.department}-${st.year}-${st.section}');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/students', {
        'actor_role': activeRole.name,
        'id': st.id,
        'reg_no': st.regNo,
        'roll_number': st.rollNumber,
        'name': st.name,
        'tamil_name': st.tamilName,
        'department': st.department,
        'year': st.year,
        'section': st.section,
        'dob': st.dob,
        'email': st.email,
        'mobile': st.mobile,
        'admission_year': st.admissionYear,
        'academic_year': st.academicYear,
        'current_semester': st.currentSemester,
        'effective_admission_date': st.effectiveAdmissionDate,
        'student_status': st.studentStatus,
      });
    }
  }

  void updateStudent(StudentRosterItem st) {
    auditEvents.insert(0, 'Updated student ${st.regNo} (${st.name})');
    notifyListeners();
    if (!isOffline) {
      api.patchJson('/students/${st.id}', {
        'reg_no': st.regNo,
        'roll_number': st.rollNumber,
        'name': st.name,
        'tamil_name': st.tamilName,
        'department': st.department,
        'year': st.year,
        'section': st.section,
        'dob': st.dob,
        'email': st.email,
        'mobile': st.mobile,
        'admission_year': st.admissionYear,
        'academic_year': st.academicYear,
        'current_semester': st.currentSemester,
        'effective_admission_date': st.effectiveAdmissionDate,
        'student_status': st.studentStatus,
      });
    }
  }

  void deleteStudent(String id) {
    allStudents.removeWhere((s) => s.id == id);
    auditEvents.insert(0, 'Removed student $id');
    notifyListeners();
    if (!isOffline) {
      api.deleteJson('/students/$id?actor_role=${activeRole.name}');
    }
  }

  String bulkImportStudents(List<StudentRosterItem> rows) {
    final existingRegs = allStudents.map((s) => s.regNo.toUpperCase()).toSet();
    final seen = <String>{};
    for (final r in rows) {
      final reg = r.regNo.toUpperCase();
      if (reg.isEmpty || r.name.trim().isEmpty) {
        return 'Validation failed: every row needs Registration No. and Name.';
      }
      if (existingRegs.contains(reg) || seen.contains(reg)) {
        return 'Duplicate Registration No. detected: $reg (import aborted).';
      }
      seen.add(reg);
    }
    allStudents.insertAll(0, rows);
    auditEvents.insert(0, 'Bulk enrolled ${rows.length} students');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/students/bulk', {
        'actor_role': activeRole.name,
        'rows': rows
            .map((r) => {
                  'reg_no': r.regNo,
                  'name': r.name,
                  'tamil_name': r.tamilName,
                  'department': r.department,
                  'year': r.year,
                  'section': r.section,
                  'dob': r.dob,
                  'email': r.email,
                  'mobile': r.mobile,
                })
            .toList(),
      });
    }
    return 'Imported ${rows.length} students successfully.';
  }

  // ── Sessions / Classes CRUD ──
  void addSession(SessionModel sess) {
    sessions.add(sess);
    auditEvents.insert(0, 'Created session P${sess.period} ${sess.classTitle} (${sess.subject})');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/sessions', {
        'actor_role': activeRole.name,
        'id': sess.id,
        'period': sess.period,
        'time_range': sess.timeRange,
        'start_time': sess.startTime,
        'class_title': sess.classTitle,
        'subject': sess.subject,
        'faculty_name': sess.facultyName,
        'room': sess.room,
        'department': sess.department,
        'sections': sess.sections,
        'is_combined': sess.isCombined,
        'is_substitute': sess.isSubstitute,
        'topic': sess.topic,
      });
    }
  }

  void updateSession(SessionModel sess) {
    auditEvents.insert(0, 'Updated session P${sess.period} ${sess.classTitle}');
    notifyListeners();
    if (!isOffline) {
      api.patchJson('/sessions/${sess.id}', {
        'period': sess.period,
        'class_title': sess.classTitle,
        'subject': sess.subject,
        'faculty_name': sess.facultyName,
        'room': sess.room,
        'time_range': sess.timeRange,
        'department': sess.department,
        'topic': sess.topic,
        'is_substitute': sess.isSubstitute,
        'is_combined': sess.isCombined,
      });
    }
  }

  bool deleteSession(SessionModel sess) {
    if (sess.submissionState == SubmissionState.submitted || sess.submissionState == SubmissionState.locked) {
      return false;
    }
    sessions.removeWhere((e) => e.id == sess.id);
    auditEvents.insert(0, 'Deleted session ${sess.classTitle} (${sess.subject})');
    notifyListeners();
    if (!isOffline) {
      api.deleteJson('/sessions/${sess.id}');
    }
    return true;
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

    departments = [
      DepartmentSummary(
        code: 'BCA',
        name: 'Computer Applications (BCA)',
        programmeName: 'B.C.A.',
        degreeType: 'UG',
        courseDuration: '3 Years',
        numSemesters: 6,
        sections: 6,
        departmentEmail: 'bca@college.edu',
        assignedHod: 'Dr. Senthil Kumar (HOD)',
        firstPeriodSubmitted: 4,
        firstPeriodTotal: 6,
        confirmedPresentPct: 89,
        pendingRequests: 5,
      ),
      DepartmentSummary(
        code: 'CS',
        name: 'Computer Science (CS)',
        programmeName: 'B.Sc. Computer Science',
        degreeType: 'UG',
        courseDuration: '3 Years',
        numSemesters: 6,
        sections: 6,
        departmentEmail: 'cs@college.edu',
        assignedHod: '',
        firstPeriodSubmitted: 6,
        firstPeriodTotal: 6,
        confirmedPresentPct: 92,
        pendingRequests: 2,
      ),
    ];

    accounts = [
      ManagedAccount(
        id: 1,
        employeeId: 'SA001',
        identifier: 'super admin',
        fullName: 'Super admin',
        designation: 'Super Admin',
        employmentStatus: 'Permanent',
        activeRole: 'superAdmin',
        department: 'Platform Ops',
      ),
    ];

    allStudents = [
      StudentRosterItem(id: 'III-BCA-A-24001', regNo: '24001', name: 'Ahmed', tamilName: 'அஹ்மத்', department: 'BCA', year: 'III', section: 'A', dob: '20-02-2007'),
      StudentRosterItem(id: 'III-BCA-B-24002', regNo: '24002', name: 'Akash', tamilName: 'ஆகாஷ்', department: 'BCA', year: 'III', section: 'B', dob: '15-04-2007'),
      ...sessions[1].roster.take(10),
    ];

    auditEvents = [
      '09:12 AM · Calendar check: Day Order IV active (Asia/Kolkata)',
      '09:00 AM · Period I register opened for II BCA · A',
      'Yesterday · Restore test verified in isolation (120 registers, 14 attachments)',
      'Yesterday · External teacher access denied for unrelated section II-CS-B (logged)',
    ];
  }
}
