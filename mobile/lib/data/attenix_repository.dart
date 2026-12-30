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

  UserRole activeRole = UserRole.superAdmin;
  List<UserRole> authorizedRoles = [UserRole.superAdmin];
  String userDisplayName = 'Super admin';
  String userUsername = '';
  String userTamilName = '';
  String userMobile = '';
  String userEmail = '';
  String userAddress = '';
  String userBio = '';
  String userProfileImage = '';
  String activeDepartment = 'Platform Ops';
  int currentDayOrder = 1; // Day Order I
  int selectedPeriod = 1;
  String todayDateLabel = 'Tue, 29 Dec 2026';
  String lastSyncLabel = 'Not synced yet';
  bool workingSaturdayConfirmed = false;
  int queuedCount = 0;

  late List<SessionModel> sessions;
  late List<AttendanceRequest> requests;
  late List<NotificationItem> notifications;
  late List<SubjectCoverage> studentSubjects;
  late List<DepartmentSummary> departments;
  late List<ManagedAccount> accounts;
  late List<StudentRosterItem> allStudents;
  List<DepartmentAccessGrantModel> accessGrants = [];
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
      _applyUserProfile(user, fallbackId: trimmedId);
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

  void _applyUserProfile(Map<String, dynamic> user, {String fallbackId = ''}) {
    userDisplayName = (user['full_name'] as String?) ?? (fallbackId.isNotEmpty ? fallbackId : userDisplayName);
    userUsername = (user['username'] as String?) ?? (user['identifier'] as String?) ?? userUsername;
    userTamilName = (user['tamil_name'] as String?) ?? '';
    userMobile = (user['mobile_number'] as String?) ?? (user['mobile'] as String?) ?? '';
    userEmail = (user['email'] as String?) ?? '';
    userAddress = (user['address'] as String?) ?? '';
    userBio = (user['bio'] as String?) ?? '';
    userProfileImage = (user['profile_image'] as String?) ?? '';
    activeDepartment = (user['department'] as String?) ?? activeDepartment;
  }

  Future<void> fetchMyProfile() async {
    if (isOffline) return;
    final res = await api.getJson('/me');
    if (res != null && res['_statusCode'] == 200 && res['user'] is Map<String, dynamic>) {
      _applyUserProfile(res['user'] as Map<String, dynamic>);
      notifyListeners();
    }
  }

  Future<String?> updateMyProfile({
    String? username,
    String? fullName,
    String? tamilName,
    String? mobileNumber,
    String? email,
    String? address,
    String? bio,
    String? profileImage,
    String? currentPassword,
    String? newPassword,
  }) async {
    final body = <String, dynamic>{};
    if (username != null) body['username'] = username.trim();
    if (fullName != null && fullName.trim().isNotEmpty) body['full_name'] = fullName.trim();
    if (tamilName != null) body['tamil_name'] = tamilName.trim();
    if (mobileNumber != null) body['mobile_number'] = mobileNumber.trim();
    if (email != null) body['email'] = email.trim();
    if (address != null) body['address'] = address.trim();
    if (bio != null) body['bio'] = bio.trim();
    if (profileImage != null) body['profile_image'] = profileImage.trim();
    if (newPassword != null && newPassword.trim().isNotEmpty) {
      body['current_password'] = (currentPassword ?? '').trim();
      body['new_password'] = newPassword.trim();
    }
    if (isOffline) return 'Connect to the internet to update your profile.';
    final res = await api.patchJson('/me', body);
    if (res == null) return 'Server unreachable. Please try again.';
    if (res['_statusCode'] != 200) {
      return (res['message'] as String?) ?? 'Could not update profile.';
    }
    if (res['access_token'] is String && (res['access_token'] as String).isNotEmpty) {
      api.authToken = res['access_token'] as String;
    }
    if (res['user'] is Map<String, dynamic>) {
      _applyUserProfile(res['user'] as Map<String, dynamic>);
    }
    notifyListeners();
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
      if (deptsRaw != null) {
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
      if (usersRaw != null) {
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
            dob: '${m['dob'] ?? ''}',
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
      if (studentsRaw != null) {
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
      if (sessRaw != null) {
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

      final grantsRaw = data['access_grants'] as List<dynamic>?;
      if (grantsRaw != null) {
        accessGrants = grantsRaw.map((e) {
          final m = e as Map<String, dynamic>;
          return DepartmentAccessGrantModel(
            id: (m['id'] as int?) ?? 0,
            requesterIdentifier: '${m['requester_identifier'] ?? ''}',
            requesterName: '${m['requester_name'] ?? ''}',
            requesterDepartment: '${m['requester_department'] ?? ''}',
            targetDepartment: '${m['target_department'] ?? ''}',
            allowedYears: ((m['allowed_years'] as List<dynamic>?) ?? const []).map((y) => '$y').toList(),
            allowedSections: ((m['allowed_sections'] as List<dynamic>?) ?? const []).map((s) => '$s').toList(),
            reason: '${m['reason'] ?? ''}',
            status: '${m['status'] ?? 'pending'}',
            reviewedBy: '${m['reviewed_by'] ?? ''}',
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
        userDisplayName = 'Faculty';
        activeDepartment = departments.isNotEmpty ? departments.first.code : '';
        break;
      case UserRole.student:
        userDisplayName = 'Student';
        activeDepartment = departments.isNotEmpty ? departments.first.code : '';
        break;
      case UserRole.departmentCoordinator:
        userDisplayName = 'Dept Coordinator';
        activeDepartment = departments.isNotEmpty ? departments.first.code : '';
        break;
      case UserRole.departmentAdmin:
        userDisplayName = 'HOD / Dept Admin';
        activeDepartment = departments.isNotEmpty ? departments.first.code : '';
        break;
      case UserRole.principal:
        userDisplayName = 'Principal';
        activeDepartment = 'All Departments';
        break;
      case UserRole.superAdmin:
        userDisplayName = 'Super admin';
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
    notifyListeners();
  }

  void signOut() {
    isSignedIn = false;
    api.authToken = null;
    notifyListeners();
  }

  SessionModel? get activeSession {
    if (sessions.isEmpty) return null;
    return sessions.firstWhere((e) => e.period == selectedPeriod, orElse: () => sessions.first);
  }

  void updateDayOrder(int order, {String? dateLabel}) {
    if (order < 1 || order > 6) return;
    currentDayOrder = order;
    if (dateLabel != null && dateLabel.trim().isNotEmpty) {
      todayDateLabel = dateLabel.trim();
    }
    auditEvents.insert(0, 'Calendar updated: $todayDateLabel · Day Order $order');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/calendar/day-order', {
        'current_day_order': order,
        'college_date_label': todayDateLabel,
        'actor_role': activeRole.name,
      });
    }
  }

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
    final idx = requests.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final req = requests[idx];
    req.status = 'Withdrawn';
    req.timeline.add('Withdrawn by requester');
    notifyListeners();
    if (!isOffline) {
      api.postJson('/requests/$id/withdraw', {});
    }
  }

  void reviewRequest(String id, String nextStatus, String note) {
    final idx = requests.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final req = requests[idx];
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
    final idx = requests.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final req = requests[idx];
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
        'dob': acc.dob,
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
        'dob': acc.dob,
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

  void enableAccount(ManagedAccount acc) {
    acc.isActive = true;
    auditEvents.insert(0, 'Enabled account ${acc.fullName} (${acc.activeRole}) by ${activeRole.shortCode}');
    notifyListeners();
    if (!isOffline) {
      api.patchJson('/users/${acc.id}', {'is_active': true});
    }
  }

  void deleteAccountPermanently(ManagedAccount acc) {
    accounts.removeWhere((x) => x.id == acc.id);
    auditEvents.insert(0, 'Deleted account ${acc.fullName} (${acc.identifier}) by ${activeRole.shortCode}');
    notifyListeners();
    if (!isOffline) {
      api.deleteJson('/users/${acc.id}?actor_role=${activeRole.name}&hard=true');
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

  Future<String?> requestDepartmentAccess(
    String targetDepartment,
    String reason, {
    List<String> allowedYears = const [],
    List<String> allowedSections = const [],
  }) async {
    final res = await api.postJson('/access-grants', {
      'target_department': targetDepartment.trim().toUpperCase(),
      'reason': reason.trim(),
      'allowed_years': allowedYears,
      'allowed_sections': allowedSections,
    });
    if (res == null) return 'Server unreachable.';
    if (res['_statusCode'] != 200 && res['_statusCode'] != 201) {
      return (res['message'] as String?) ?? 'Could not submit access request.';
    }
    await refreshFromServer();
    return null;
  }

  Future<String?> decideDepartmentAccess(
    int grantId,
    String status, {
    List<String>? allowedYears,
    List<String>? allowedSections,
  }) async {
    final body = <String, dynamic>{'status': status};
    if (allowedYears != null) body['allowed_years'] = allowedYears;
    if (allowedSections != null) body['allowed_sections'] = allowedSections;
    final res = await api.postJson('/access-grants/$grantId/decision', body);
    if (res == null) return 'Server unreachable.';
    if (res['_statusCode'] != 200) {
      return (res['message'] as String?) ?? 'Could not update access grant.';
    }
    await refreshFromServer();
    return null;
  }

  String _formatNowIst() {
    final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final h = ist.hour > 12 ? ist.hour - 12 : (ist.hour == 0 ? 12 : ist.hour);
    final m = ist.minute.toString().padLeft(2, '0');
    final ampm = ist.hour >= 12 ? 'PM' : 'AM';
    return '${h.toString().padLeft(2, '0')}:$m $ampm IST';
  }

  void _seed() {
    sessions = [];
    requests = [];
    notifications = [];
    studentSubjects = [];
    departments = [];
    allStudents = [];
    auditEvents = [];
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
  }
}
