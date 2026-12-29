enum UserRole {
  student,
  faculty,
  departmentCoordinator,
  departmentAdmin,
  principal,
  superAdmin,
}

extension UserRoleExt on UserRole {
  String get label {
    switch (this) {
      case UserRole.student:
        return 'Student';
      case UserRole.faculty:
        return 'Faculty';
      case UserRole.departmentCoordinator:
        return 'Dept Coordinator (DC)';
      case UserRole.departmentAdmin:
        return 'HOD / Dept Admin (DA)';
      case UserRole.principal:
        return 'Principal';
      case UserRole.superAdmin:
        return 'Super Admin (SA)';
    }
  }

  String get shortCode {
    switch (this) {
      case UserRole.student:
        return 'STU';
      case UserRole.faculty:
        return 'FAC';
      case UserRole.departmentCoordinator:
        return 'DC';
      case UserRole.departmentAdmin:
        return 'DA';
      case UserRole.principal:
        return 'PRN';
      case UserRole.superAdmin:
        return 'SA';
    }
  }
}

enum AttendanceMark { unmarked, present, absent, late, od }

extension AttendanceMarkExt on AttendanceMark {
  String get code {
    switch (this) {
      case AttendanceMark.present:
        return 'P';
      case AttendanceMark.absent:
        return 'A';
      case AttendanceMark.late:
        return 'L';
      case AttendanceMark.od:
        return 'OD';
      case AttendanceMark.unmarked:
        return '—';
    }
  }

  String get label {
    switch (this) {
      case AttendanceMark.present:
        return 'Present';
      case AttendanceMark.absent:
        return 'Absent';
      case AttendanceMark.late:
        return 'Late';
      case AttendanceMark.od:
        return 'OD';
      case AttendanceMark.unmarked:
        return 'Unmarked';
    }
  }
}

enum SubmissionState {
  notStarted,
  draft,
  queuedOffline,
  syncing,
  submitted,
  locked,
  conflicted,
  rejected,
}

extension SubmissionStateExt on SubmissionState {
  String get label {
    switch (this) {
      case SubmissionState.notStarted:
        return 'Pending';
      case SubmissionState.draft:
        return 'Saved draft';
      case SubmissionState.queuedOffline:
        return 'Waiting to sync';
      case SubmissionState.syncing:
        return 'Synchronising';
      case SubmissionState.submitted:
        return 'Submitted';
      case SubmissionState.locked:
        return 'Locked';
      case SubmissionState.conflicted:
        return 'Conflict review';
      case SubmissionState.rejected:
        return 'Rejected';
    }
  }
}

class StudentRosterItem {
  final String id;
  String regNo;
  String rollNumber;
  String name;
  String tamilName;
  String department;
  String year; // 'I', 'II', 'III'
  String section; // 'A' or 'B'
  String dob;
  String email;
  String mobile;
  String admissionYear;
  String academicYear;
  int currentSemester;
  String effectiveAdmissionDate;
  String studentStatus;
  AttendanceMark mark;
  String? arrivalTime; // e.g. "09:34 AM"

  StudentRosterItem({
    required this.id,
    required this.regNo,
    this.rollNumber = '',
    required this.name,
    required this.tamilName,
    this.department = 'BCA',
    this.year = 'III',
    required this.section,
    this.dob = '',
    this.email = '',
    this.mobile = '',
    this.admissionYear = '2024',
    this.academicYear = '2026-2027',
    this.currentSemester = 5,
    this.effectiveAdmissionDate = '',
    this.studentStatus = 'Active',
    this.mark = AttendanceMark.unmarked,
    this.arrivalTime,
  });

  StudentRosterItem copy() => StudentRosterItem(
        id: id,
        regNo: regNo,
        rollNumber: rollNumber,
        name: name,
        tamilName: tamilName,
        department: department,
        year: year,
        section: section,
        dob: dob,
        email: email,
        mobile: mobile,
        admissionYear: admissionYear,
        academicYear: academicYear,
        currentSemester: currentSemester,
        effectiveAdmissionDate: effectiveAdmissionDate,
        studentStatus: studentStatus,
        mark: mark,
        arrivalTime: arrivalTime,
      );
}

class SessionModel {
  final String id;
  int period; // 1..5
  String timeRange;
  String startTime; // e.g. "09:00 AM"
  String classTitle;
  String subject;
  String facultyName;
  String room;
  bool isCombined;
  bool isSubstitute;
  bool isMandatory;
  String department;
  final List<String> sections; // ['A', 'B']
  final List<StudentRosterItem> roster;
  String sessionStatus; // 'conducted', 'cancelled', 'rescheduled'
  String actualSubject;
  String actualFaculty;
  String activityType; // 'Same as scheduled', 'Placement', 'Soft skills', 'N/A', etc.
  String topic;
  String remarks;
  String changeReason;
  SubmissionState submissionState;
  DateTime? firstAcceptedUtc;
  String? operationId;
  int revision;

  SessionModel({
    required this.id,
    required this.period,
    required this.timeRange,
    required this.startTime,
    required this.classTitle,
    required this.subject,
    required this.facultyName,
    required this.room,
    this.isCombined = false,
    this.isSubstitute = false,
    this.isMandatory = false,
    required this.department,
    required this.sections,
    required this.roster,
    this.sessionStatus = 'conducted',
    String? actualSubject,
    String? actualFaculty,
    this.activityType = 'Same as scheduled',
    this.topic = '',
    this.remarks = '',
    this.changeReason = '',
    this.submissionState = SubmissionState.notStarted,
    this.firstAcceptedUtc,
    this.operationId,
    this.revision = 0,
  })  : actualSubject = actualSubject ?? subject,
        actualFaculty = actualFaculty ?? facultyName;

  int get totalCount => roster.length;
  int get presentCount => roster.where((s) => s.mark == AttendanceMark.present).length;
  int get absentCount => roster.where((s) => s.mark == AttendanceMark.absent).length;
  int get lateCount => roster.where((s) => s.mark == AttendanceMark.late).length;
  int get odCount => roster.where((s) => s.mark == AttendanceMark.od).length;
  int get unmarkedCount => roster.where((s) => s.mark == AttendanceMark.unmarked).length;
  int get physicalPresentCount => presentCount + lateCount; // Late counted once!

  int remainingEditSeconds(DateTime nowUtc) {
    if (firstAcceptedUtc == null || submissionState != SubmissionState.submitted) return 0;
    final elapsed = nowUtc.difference(firstAcceptedUtc!).inSeconds;
    final rem = 300 - elapsed;
    return rem > 0 ? rem : 0;
  }
}

class AttendanceRequest {
  final String id;
  String type; // Leave, Medical, OD, Early Exit, Correction, Exemption, Grievance
  String date;
  String periodLabel;
  final String applicantName;
  final String department;
  String reason;
  final bool hasAttachment;
  String status; // Pending DC, Verified (Pending DA), Approved, Rejected, Withdrawn
  String decisionNote;
  final List<String> timeline;

  AttendanceRequest({
    required this.id,
    required this.type,
    required this.date,
    required this.periodLabel,
    required this.applicantName,
    required this.department,
    required this.reason,
    this.hasAttachment = false,
    required this.status,
    this.decisionNote = '',
    required this.timeline,
  });
}

class NotificationItem {
  final String id;
  final String title;
  final String body;
  final String timeLabel;
  final bool isToday;
  bool unread;
  final String tag;

  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.timeLabel,
    required this.isToday,
    this.unread = true,
    this.tag = 'Alert',
  });
}

class SubjectCoverage {
  final String code;
  final String name;
  final int attended;
  final int recorded;
  final int conducted;

  const SubjectCoverage({
    required this.code,
    required this.name,
    required this.attended,
    required this.recorded,
    required this.conducted,
  });

  String get subjectPct =>
      recorded == 0 ? 'N/A' : '${((attended * 100.0) / recorded).toStringAsFixed(2)}%';
  String get coveragePct =>
      conducted == 0 ? 'N/A' : '${((recorded * 100.0) / conducted).toStringAsFixed(2)}%';
  String get coverageSummary => '$recorded of $conducted recorded · $coveragePct coverage';
}

class DepartmentSummary {
  String code;
  String name;
  String programmeName;
  String degreeType; // UG / PG
  String courseDuration;
  int numSemesters;
  int sections;
  String departmentEmail;
  String assignedHod;
  int firstPeriodSubmitted;
  int firstPeriodTotal;
  int confirmedPresentPct;
  int pendingRequests;
  bool isClosedToday;

  DepartmentSummary({
    required this.code,
    required this.name,
    this.programmeName = '',
    this.degreeType = 'UG',
    this.courseDuration = '3 Years',
    this.numSemesters = 6,
    required this.sections,
    this.departmentEmail = '',
    this.assignedHod = '',
    required this.firstPeriodSubmitted,
    required this.firstPeriodTotal,
    required this.confirmedPresentPct,
    required this.pendingRequests,
    this.isClosedToday = false,
  });

  int get missingRegisters => firstPeriodTotal - firstPeriodSubmitted;
}

class ManagedAccount {
  int id;
  String employeeId;
  String identifier;
  String fullName;
  String tamilName;
  String designation;
  String mobileNumber;
  String dob;
  String dateOfJoining;
  String employmentStatus; // Permanent / Temporary / Guest
  String approvalStatus; // Approved / Pending HOD Approval
  List<String> roles;
  String activeRole;
  String department;
  bool isActive;

  ManagedAccount({
    required this.id,
    this.employeeId = '',
    required this.identifier,
    required this.fullName,
    this.tamilName = '',
    this.designation = 'Assistant Professor',
    this.mobileNumber = '',
    this.dob = '',
    this.dateOfJoining = '',
    this.employmentStatus = 'Permanent',
    this.approvalStatus = 'Approved',
    List<String>? roles,
    required this.activeRole,
    required this.department,
    this.isActive = true,
  }) : roles = roles ?? [activeRole];

  String get displayRoles {
    final labels = roles.map((r) {
      switch (r) {
        case 'superAdmin':
          return 'SA';
        case 'principal':
          return 'Principal';
        case 'departmentAdmin':
          return 'DA';
        case 'departmentCoordinator':
          return 'DC';
        case 'faculty':
          return 'Faculty';
        case 'student':
          return 'Student';
        default:
          return r;
      }
    }).toList();
    return labels.join(' + ');
  }
}

class DepartmentAccessGrantModel {
  final int id;
  final String requesterIdentifier;
  final String requesterName;
  final String requesterDepartment;
  final String targetDepartment;
  final List<String> allowedYears;
  final List<String> allowedSections;
  final String reason;
  String status; // pending | approved | rejected | revoked
  String reviewedBy;

  DepartmentAccessGrantModel({
    required this.id,
    required this.requesterIdentifier,
    required this.requesterName,
    required this.requesterDepartment,
    required this.targetDepartment,
    this.allowedYears = const [],
    this.allowedSections = const [],
    required this.reason,
    required this.status,
    this.reviewedBy = '',
  });

  String get scopeLabel {
    final y = allowedYears.isEmpty ? 'All years' : 'Year ${allowedYears.join(', ')}';
    final s = allowedSections.isEmpty ? 'All classes' : 'Class ${allowedSections.join(', ')}';
    return '$y · $s';
  }
}

