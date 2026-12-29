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
  final String regNo;
  final String name;
  final String tamilName;
  final String section; // 'A' or 'B'
  AttendanceMark mark;
  String? arrivalTime; // e.g. "09:34 AM"

  StudentRosterItem({
    required this.id,
    required this.regNo,
    required this.name,
    required this.tamilName,
    required this.section,
    this.mark = AttendanceMark.unmarked,
    this.arrivalTime,
  });

  StudentRosterItem copy() => StudentRosterItem(
        id: id,
        regNo: regNo,
        name: name,
        tamilName: tamilName,
        section: section,
        mark: mark,
        arrivalTime: arrivalTime,
      );
}

class SessionModel {
  final String id;
  final int period; // 1..5
  final String timeRange;
  final String startTime; // e.g. "09:00 AM"
  final String classTitle;
  final String subject;
  final String facultyName;
  final String room;
  final bool isCombined;
  final bool isSubstitute;
  final bool isMandatory;
  final String department;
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
  final String type; // Leave, Medical, OD, Early Exit, Correction, Exemption, Grievance
  final String date;
  final String periodLabel;
  final String applicantName;
  final String department;
  final String reason;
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
  final String code;
  final String name;
  final int sections;
  final int firstPeriodSubmitted;
  final int firstPeriodTotal;
  final int confirmedPresentPct;
  final int pendingRequests;
  final bool isClosedToday;

  const DepartmentSummary({
    required this.code,
    required this.name,
    required this.sections,
    required this.firstPeriodSubmitted,
    required this.firstPeriodTotal,
    required this.confirmedPresentPct,
    required this.pendingRequests,
    this.isClosedToday = false,
  });

  int get missingRegisters => firstPeriodTotal - firstPeriodSubmitted;
}
