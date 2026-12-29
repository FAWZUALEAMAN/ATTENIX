import 'package:material_ui/material_ui.dart';
import '../data/attenix_repository.dart';
import '../models/attenix_models.dart';
import '../models/permissions.dart';
import '../theme/attenix_theme.dart';

Future<bool> confirmDelete(BuildContext context, String title, String message) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AttenixColors.absent),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
  return res ?? false;
}

void showDepartmentSheet(BuildContext context, AttenixController c, {DepartmentSummary? existing}) {
  final isEdit = existing != null;
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final codeCtrl = TextEditingController(text: existing?.code ?? '');
  final progCtrl = TextEditingController(text: existing?.programmeName ?? '');
  final durationCtrl = TextEditingController(text: existing?.courseDuration ?? '3 Years');
  final semCtrl = TextEditingController(text: '${existing?.numSemesters ?? 6}');
  final secCtrl = TextEditingController(text: '${existing?.sections ?? 4}');
  final emailCtrl = TextEditingController(text: existing?.departmentEmail ?? '');
  final hodCtrl = TextEditingController(text: existing?.assignedHod ?? '');
  String degreeType = existing?.degreeType ?? 'UG';
  bool closedToday = existing?.isClosedToday ?? false;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(isEdit ? 'Edit department' : 'Add department', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Authority: Super Admin & Principal', style: Theme.of(ctx).textTheme.labelSmall),
              const SizedBox(height: 12),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Department name *', isDense: true)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: codeCtrl,
                      enabled: !isEdit,
                      decoration: const InputDecoration(labelText: 'Code * (e.g. BCA)', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: degreeType,
                      decoration: const InputDecoration(labelText: 'Degree type', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'UG', child: Text('UG')),
                        DropdownMenuItem(value: 'PG', child: Text('PG')),
                      ],
                      onChanged: (v) => setSheet(() => degreeType = v ?? 'UG'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: progCtrl, decoration: const InputDecoration(labelText: 'Programme name *', isDense: true)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: durationCtrl, decoration: const InputDecoration(labelText: 'Duration', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: semCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Semesters', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: secCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sections', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Department email', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: hodCtrl, decoration: const InputDecoration(labelText: 'Assigned HOD (optional — assign later)', isDense: true)),
              if (isEdit)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Department closed today'),
                  subtitle: const Text('Excludes classes without pausing common Day Order'),
                  value: closedToday,
                  onChanged: (v) => setSheet(() => closedToday = v),
                ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  final code = codeCtrl.text.trim().toUpperCase();
                  final name = nameCtrl.text.trim();
                  if (code.isEmpty || name.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Department name and code are required.')));
                    return;
                  }
                  if (isEdit) {
                    existing
                      ..name = name
                      ..programmeName = progCtrl.text.trim()
                      ..degreeType = degreeType
                      ..courseDuration = durationCtrl.text.trim()
                      ..numSemesters = int.tryParse(semCtrl.text.trim()) ?? existing.numSemesters
                      ..sections = int.tryParse(secCtrl.text.trim()) ?? existing.sections
                      ..departmentEmail = emailCtrl.text.trim()
                      ..assignedHod = hodCtrl.text.trim()
                      ..isClosedToday = closedToday;
                    c.updateDepartment(existing);
                  } else {
                    final secs = int.tryParse(secCtrl.text.trim()) ?? 4;
                    c.addDepartment(DepartmentSummary(
                      code: code,
                      name: name,
                      programmeName: progCtrl.text.trim().isEmpty ? name : progCtrl.text.trim(),
                      degreeType: degreeType,
                      courseDuration: durationCtrl.text.trim(),
                      numSemesters: int.tryParse(semCtrl.text.trim()) ?? 6,
                      sections: secs,
                      departmentEmail: emailCtrl.text.trim(),
                      assignedHod: hodCtrl.text.trim(),
                      firstPeriodSubmitted: 0,
                      firstPeriodTotal: secs,
                      confirmedPresentPct: 0,
                      pendingRequests: 0,
                    ));
                  }
                  Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Save changes' : 'Create department'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void showFacultySheet(BuildContext context, AttenixController c, {ManagedAccount? existing}) {
  final isEdit = existing != null;
  final empCtrl = TextEditingController(text: existing?.employeeId ?? 'FAC00${c.accounts.length + 1}');
  final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
  final deptCtrl = TextEditingController(text: existing?.department ?? 'BCA');
  final desigCtrl = TextEditingController(text: existing?.designation ?? 'Assistant Professor');
  final emailCtrl = TextEditingController(text: existing?.identifier ?? '');
  final mobileCtrl = TextEditingController(text: existing?.mobileNumber ?? '');
  final dobCtrl = TextEditingController(text: existing?.dob ?? '');
  String empStatus = existing?.employmentStatus ?? 'Permanent';
  String accStatus = (existing?.isActive ?? true) ? 'Active' : 'Inactive';
  final requiresApproval = !isEdit && c.activeRole == UserRole.departmentCoordinator;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(isEdit ? 'Edit faculty account' : 'Add faculty account', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                requiresApproval
                    ? 'DC submission requires HOD approval. Password auto-set from DOB (DDMMYYYY).'
                    : 'Password is automatically generated from Date of Birth (DDMMYYYY).',
                style: TextStyle(fontSize: 12, color: requiresApproval ? AttenixColors.late : AttenixColors.mutedInk, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: TextField(controller: empCtrl, decoration: const InputDecoration(labelText: 'Employee ID *', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Department *', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full name * (e.g. Dr. Arun Kumar)', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: desigCtrl, decoration: const InputDecoration(labelText: 'Designation', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Institutional email *', isDense: true)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: mobileCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: dobCtrl,
                      keyboardType: TextInputType.datetime,
                      decoration: const InputDecoration(labelText: 'DOB * (DD-MM-YYYY)', isDense: true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: empStatus,
                      decoration: const InputDecoration(labelText: 'Employment', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'Permanent', child: Text('Permanent')),
                        DropdownMenuItem(value: 'Temporary', child: Text('Temporary')),
                        DropdownMenuItem(value: 'Guest', child: Text('Guest')),
                      ],
                      onChanged: (v) => setSheet(() => empStatus = v ?? 'Permanent'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: accStatus,
                      decoration: const InputDecoration(labelText: 'Account status', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'Active', child: Text('Active')),
                        DropdownMenuItem(value: 'Inactive', child: Text('Inactive')),
                      ],
                      onChanged: (v) => setSheet(() => accStatus = v ?? 'Active'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  final dobDigits = dobCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
                  if (nameCtrl.text.trim().isEmpty || emailCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Full name and email are required.')));
                    return;
                  }
                  if ((existing?.activeRole ?? 'faculty') != 'superAdmin' && dobDigits.length != 8) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Enter a valid Date of Birth (DD-MM-YYYY or DDMMYYYY).')));
                    return;
                  }
                  if (isEdit) {
                    existing
                      ..employeeId = empCtrl.text.trim()
                      ..fullName = nameCtrl.text.trim()
                      ..department = deptCtrl.text.trim()
                      ..designation = desigCtrl.text.trim()
                      ..identifier = emailCtrl.text.trim()
                      ..mobileNumber = mobileCtrl.text.trim()
                      ..dob = dobCtrl.text.trim()
                      ..employmentStatus = empStatus
                      ..isActive = accStatus == 'Active';
                    c.updateAccount(existing);
                  } else {
                    c.addAccount(ManagedAccount(
                      id: 0,
                      employeeId: empCtrl.text.trim(),
                      identifier: emailCtrl.text.trim(),
                      fullName: nameCtrl.text.trim(),
                      designation: desigCtrl.text.trim(),
                      mobileNumber: mobileCtrl.text.trim(),
                      dob: dobCtrl.text.trim(),
                      employmentStatus: empStatus,
                      activeRole: c.activeRole == UserRole.superAdmin ? 'principal' : 'faculty',
                      department: deptCtrl.text.trim(),
                      isActive: accStatus == 'Active',
                    ));
                  }
                  Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Save changes' : (requiresApproval ? 'Submit for HOD approval' : 'Create faculty')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void showAppointRoleDialog(BuildContext context, AttenixController c, ManagedAccount account) {
  final options = <String, String>{
    if (AttenixPermissions.canCreate('appoint_principal', c.activeRole)) 'principal': 'Principal',
    if (AttenixPermissions.canCreate('appoint_hod', c.activeRole)) 'departmentAdmin': 'HOD / Department Admin',
    if (AttenixPermissions.canCreate('appoint_dc', c.activeRole)) 'departmentCoordinator': 'Department Coordinator (DC)',
  };
  if (options.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your current role cannot appoint leadership positions.')));
    return;
  }
  String chosen = options.keys.first;
  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Appoint role (existing account)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reuses ${account.fullName} without creating a duplicate account.', style: Theme.of(ctx).textTheme.bodyMedium),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: chosen,
              decoration: const InputDecoration(labelText: 'Position', isDense: true),
              items: options.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (v) => setD(() => chosen = v ?? chosen),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              c.appointRoleToExisting(account, chosen);
              Navigator.pop(ctx);
            },
            child: const Text('Appoint'),
          ),
        ],
      ),
    ),
  );
}

void showStudentSheet(BuildContext context, AttenixController c, {StudentRosterItem? existing}) {
  final isEdit = existing != null;
  final regCtrl = TextEditingController(text: existing?.regNo ?? '');
  final rollCtrl = TextEditingController(text: existing?.rollNumber ?? '');
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final tamilCtrl = TextEditingController(text: existing?.tamilName ?? '');
  final deptCtrl = TextEditingController(
    text: existing?.department ?? (c.activeDepartment.isNotEmpty && c.activeDepartment != 'All Departments' ? c.activeDepartment : (c.departments.isNotEmpty ? c.departments.first.code : 'BCA')),
  );
  final yearCtrl = TextEditingController(text: existing?.year ?? 'III');
  final secCtrl = TextEditingController(text: existing?.section ?? 'A');
  final dobCtrl = TextEditingController(text: existing?.dob ?? '20-02-2007');
  final emailCtrl = TextEditingController(text: existing?.email ?? '');
  final mobileCtrl = TextEditingController(text: existing?.mobile ?? '');
  final admYearCtrl = TextEditingController(text: existing?.admissionYear ?? '2024');
  final acadYearCtrl = TextEditingController(text: existing?.academicYear ?? '2026-2027');
  final semCtrl = TextEditingController(text: '${existing?.currentSemester ?? 5}');
  String status = existing?.studentStatus ?? 'Active';

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(isEdit ? 'Edit student' : 'Add student', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: TextField(controller: regCtrl, decoration: const InputDecoration(labelText: 'Registration No. *', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: rollCtrl, decoration: const InputDecoration(labelText: 'Roll number', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full name *', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: tamilCtrl, decoration: const InputDecoration(labelText: 'Tamil name (optional)', isDense: true)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Dept *', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: yearCtrl, decoration: const InputDecoration(labelText: 'Year *', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: secCtrl, decoration: const InputDecoration(labelText: 'Section *', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: dobCtrl, decoration: const InputDecoration(labelText: 'DOB * (DDMMYYYY)', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: admYearCtrl, decoration: const InputDecoration(labelText: 'Admission yr', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: semCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Semester', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: acadYearCtrl, decoration: const InputDecoration(labelText: 'Academic year', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: status,
                      decoration: const InputDecoration(labelText: 'Status', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'Active', child: Text('Active')),
                        DropdownMenuItem(value: 'Transferred', child: Text('Transferred')),
                        DropdownMenuItem(value: 'Graduated', child: Text('Graduated')),
                        DropdownMenuItem(value: 'Inactive', child: Text('Inactive')),
                      ],
                      onChanged: (v) => setSheet(() => status = v ?? 'Active'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: mobileCtrl, decoration: const InputDecoration(labelText: 'Mobile', isDense: true))),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  final reg = regCtrl.text.trim().toUpperCase();
                  final name = nameCtrl.text.trim();
                  if (reg.isEmpty || name.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Registration No. and Name are required.')));
                    return;
                  }
                  if (isEdit) {
                    existing
                      ..regNo = reg
                      ..rollNumber = rollCtrl.text.trim()
                      ..name = name
                      ..tamilName = tamilCtrl.text.trim().isEmpty ? name : tamilCtrl.text.trim()
                      ..department = deptCtrl.text.trim().toUpperCase()
                      ..year = yearCtrl.text.trim().toUpperCase()
                      ..section = secCtrl.text.trim().toUpperCase()
                      ..dob = dobCtrl.text.trim()
                      ..email = emailCtrl.text.trim()
                      ..mobile = mobileCtrl.text.trim()
                      ..admissionYear = admYearCtrl.text.trim()
                      ..academicYear = acadYearCtrl.text.trim()
                      ..currentSemester = int.tryParse(semCtrl.text.trim()) ?? existing.currentSemester
                      ..studentStatus = status;
                    c.updateStudent(existing);
                  } else {
                    c.addStudent(StudentRosterItem(
                      id: '${deptCtrl.text.trim().toUpperCase()}-${secCtrl.text.trim().toUpperCase()}-$reg',
                      regNo: reg,
                      rollNumber: rollCtrl.text.trim(),
                      name: name,
                      tamilName: tamilCtrl.text.trim().isEmpty ? name : tamilCtrl.text.trim(),
                      department: deptCtrl.text.trim().toUpperCase(),
                      year: yearCtrl.text.trim().toUpperCase(),
                      section: secCtrl.text.trim().toUpperCase(),
                      dob: dobCtrl.text.trim(),
                      email: emailCtrl.text.trim(),
                      mobile: mobileCtrl.text.trim(),
                      admissionYear: admYearCtrl.text.trim(),
                      academicYear: acadYearCtrl.text.trim(),
                      currentSemester: int.tryParse(semCtrl.text.trim()) ?? 5,
                      studentStatus: status,
                    ));
                  }
                  Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Save changes' : 'Enroll student'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void showBulkStudentUploadSheet(BuildContext context, AttenixController c) {
  final defaultDept = c.activeDepartment.isNotEmpty && c.activeDepartment != 'All Departments'
      ? c.activeDepartment
      : (c.departments.isNotEmpty ? c.departments.first.code : 'BCA');
  final pasteCtrl = TextEditingController();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Bulk student upload', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'Format: S.No, Registration No., Name, Department, Year, Section, DOB, Email, Mobile',
            style: TextStyle(fontSize: 12, color: AttenixColors.mutedInk),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: pasteCtrl,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Paste CSV or Excel rows',
              hintText: '1,24001,Student Name,$defaultDept,III,A,20-02-2007,,',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Validate & import'),
            onPressed: () {
              final lines = pasteCtrl.text.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
              final parsed = <StudentRosterItem>[];
              for (final line in lines) {
                final parts = line.split(RegExp(r'[,\t]')).map((p) => p.trim()).toList();
                if (parts.length < 5) continue;
                final isSerial = RegExp(r'^\d+$').hasMatch(parts[0]) || RegExp(r'^s\.?no', caseSensitive: false).hasMatch(parts[0]);
                final off = isSerial ? 1 : 0;
                if (parts.length < off + 5) continue;
                final reg = parts[off].toUpperCase();
                final name = parts[off + 1];
                if (reg.isEmpty || name.isEmpty || reg.startsWith('REG')) continue;
                final dept = (parts[off + 2].isEmpty ? defaultDept : parts[off + 2]).toUpperCase();
                final year = (parts[off + 3].isEmpty ? 'III' : parts[off + 3]).toUpperCase();
                final sec = (parts[off + 4].isEmpty ? 'A' : parts[off + 4]).toUpperCase();
                parsed.add(StudentRosterItem(
                  id: '$dept-$sec-$reg',
                  regNo: reg,
                  name: name,
                  tamilName: name,
                  department: dept,
                  year: year,
                  section: sec,
                  dob: parts.length > off + 5 ? parts[off + 5] : '',
                  email: parts.length > off + 6 ? parts[off + 6] : '',
                  mobile: parts.length > off + 7 ? parts[off + 7] : '',
                ));
              }
              if (parsed.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('No valid student rows found. Use comma-separated columns.')),
                );
                return;
              }
              final msg = c.bulkImportStudents(parsed);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
            },
          ),
        ],
      ),
    ),
  );
}

void showSessionSheet(BuildContext context, AttenixController c, {SessionModel? existing}) {
  final isEdit = existing != null;
  final titleCtrl = TextEditingController(text: existing?.classTitle ?? '');
  final subjectCtrl = TextEditingController(text: existing?.subject ?? '');
  final facultyCtrl = TextEditingController(text: existing?.facultyName ?? c.userDisplayName);
  final roomCtrl = TextEditingController(text: existing?.room ?? 'Room 204');
  final timeCtrl = TextEditingController(text: existing?.timeRange ?? '03:00 – 03:50');
  final topicCtrl = TextEditingController(text: existing?.topic ?? '');
  int period = existing?.period ?? 5;
  bool isSub = existing?.isSubstitute ?? false;
  bool isComb = existing?.isCombined ?? false;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(isEdit ? 'Edit class / session' : 'Add class / session', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: period,
                      decoration: const InputDecoration(labelText: 'Period', isDense: true),
                      items: [1, 2, 3, 4, 5].map((p) => DropdownMenuItem(value: p, child: Text('Period $p'))).toList(),
                      onChanged: (v) => setSheet(() => period = v ?? 1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: timeCtrl, decoration: const InputDecoration(labelText: 'Time range', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Class & section * (e.g. III BCA · A)', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject *', isDense: true)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: facultyCtrl, decoration: const InputDecoration(labelText: 'Faculty', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: roomCtrl, decoration: const InputDecoration(labelText: 'Room', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: topicCtrl, decoration: const InputDecoration(labelText: 'Topic / notes', isDense: true)),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Substitute session'),
                value: isSub,
                onChanged: (v) => setSheet(() => isSub = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Combined same-year sections'),
                value: isComb,
                onChanged: (v) => setSheet(() => isComb = v),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty || subjectCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Class title and subject are required.')));
                    return;
                  }
                  if (isEdit) {
                    existing
                      ..period = period
                      ..timeRange = timeCtrl.text.trim()
                      ..classTitle = titleCtrl.text.trim()
                      ..subject = subjectCtrl.text.trim()
                      ..facultyName = facultyCtrl.text.trim()
                      ..room = roomCtrl.text.trim()
                      ..topic = topicCtrl.text.trim()
                      ..isSubstitute = isSub
                      ..isCombined = isComb;
                    c.updateSession(existing);
                  } else {
                    c.addSession(SessionModel(
                      id: 'S-CUSTOM-${DateTime.now().millisecondsSinceEpoch}',
                      period: period,
                      timeRange: timeCtrl.text.trim(),
                      startTime: timeCtrl.text.split('–').first.trim(),
                      classTitle: titleCtrl.text.trim(),
                      subject: subjectCtrl.text.trim(),
                      facultyName: facultyCtrl.text.trim(),
                      room: roomCtrl.text.trim(),
                      department: c.activeDepartment == 'All Departments' ? 'BCA' : c.activeDepartment,
                      sections: const ['A'],
                      isSubstitute: isSub,
                      isCombined: isComb,
                      topic: topicCtrl.text.trim(),
                      roster: const [],
                    ));
                  }
                  Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Save changes' : 'Create session'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void showPermissionMatrixSheet(BuildContext context) {
  String glyph(CreationAccess a) {
    switch (a) {
      case CreationAccess.allow:
        return '✅';
      case CreationAccess.approvalRequired:
        return '🟡';
      case CreationAccess.deny:
        return '❌';
    }
  }

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Text('Account permission matrix', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text('✅ Allowed   🟡 Requires HOD approval   ❌ Denied', style: TextStyle(fontSize: 12, color: AttenixColors.mutedInk)),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 14,
              columns: const [
                DataColumn(label: Text('Permission')),
                DataColumn(label: Text('SA')),
                DataColumn(label: Text('PRN')),
                DataColumn(label: Text('HOD')),
                DataColumn(label: Text('DC')),
                DataColumn(label: Text('FAC')),
                DataColumn(label: Text('STU')),
              ],
              rows: AttenixPermissions.matrixLabels.map((entry) {
                return DataRow(cells: [
                  DataCell(Text(entry.$1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                  DataCell(Text(glyph(AttenixPermissions.creationAccess(entry.$2, UserRole.superAdmin)))),
                  DataCell(Text(glyph(AttenixPermissions.creationAccess(entry.$2, UserRole.principal)))),
                  DataCell(Text(glyph(AttenixPermissions.creationAccess(entry.$2, UserRole.departmentAdmin)))),
                  DataCell(Text(glyph(AttenixPermissions.creationAccess(entry.$2, UserRole.departmentCoordinator)))),
                  DataCell(Text(glyph(AttenixPermissions.creationAccess(entry.$2, UserRole.faculty)))),
                  DataCell(Text(glyph(AttenixPermissions.creationAccess(entry.$2, UserRole.student)))),
                ]);
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          Text('Hierarchy', style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'SA → Department, Principal, DA/HOD, DC, Faculty & Bulk Faculty (no Students)\n'
                'Principal → Department, DA/HOD, DC, Faculty, Students & Bulk uploads\n'
                'DA/HOD (Faculty + DA) → DC, Faculty, Students & Bulk uploads (own dept)\n'
                'DC (Faculty + DC) → Students (direct) · Faculty (requires HOD approval)\n'
                'Replacing an HOD removes DA while retaining their Faculty account.\n'
                'No independent self-registration for faculty or students.',
                style: TextStyle(fontSize: 13, height: 1.45),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
