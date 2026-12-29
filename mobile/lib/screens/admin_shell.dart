import 'package:material_ui/material_ui.dart';
import '../data/attenix_repository.dart';
import '../models/attenix_models.dart';
import '../models/permissions.dart';
import '../theme/attenix_theme.dart';
import '../widgets/attenix_components.dart';
import 'crud_sheets.dart';
import 'faculty_shell.dart';
import 'notifications_sheet.dart';

/// Adaptive workspace for Principal, Department Admin (HOD),
/// Department Coordinator (DC), and Super Admin (SA) with permission-enforced CRUD.
class AdminShell extends StatefulWidget {
  final AttenixController controller;
  const AdminShell({super.key, required this.controller});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final role = c.activeRole;

    final List<NavigationDestination> destinations;
    final List<Widget> pages;

    if (role == UserRole.superAdmin) {
      destinations = const [
        NavigationDestination(icon: Icon(Icons.dns_outlined), label: 'System'),
        NavigationDestination(icon: Icon(Icons.manage_accounts_outlined), label: 'Accounts'),
        NavigationDestination(icon: Icon(Icons.account_balance_outlined), label: 'Depts'),
        NavigationDestination(icon: Icon(Icons.policy_outlined), label: 'Audit'),
        NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
      ];
      pages = [
        _SuperAdminSystemTab(controller: c),
        _AccountsTab(controller: c),
        _DepartmentsTab(controller: c),
        _AuditTab(controller: c),
        ProfileTab(controller: c),
      ];
    } else if (role == UserRole.principal) {
      destinations = const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Overview'),
        NavigationDestination(icon: Icon(Icons.account_balance_outlined), label: 'Departments'),
        NavigationDestination(icon: Icon(Icons.manage_accounts_outlined), label: 'Accounts'),
        NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Calendar'),
        NavigationDestination(icon: Icon(Icons.more_horiz_rounded), label: 'More'),
      ];
      pages = [
        _AdminOverviewTab(controller: c),
        _DepartmentsTab(controller: c),
        _AccountsTab(controller: c),
        _CalendarTab(controller: c),
        ProfileTab(controller: c),
      ];
    } else {
      // DA / DC
      destinations = const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Overview'),
        NavigationDestination(icon: Icon(Icons.grid_view_outlined), label: 'Classes'),
        NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Calendar'),
        NavigationDestination(icon: Icon(Icons.rule_folder_outlined), label: 'Reviews'),
        NavigationDestination(icon: Icon(Icons.more_horiz_rounded), label: 'More'),
      ];
      pages = [
        _AdminOverviewTab(controller: c),
        _TimetableEditorTab(controller: c),
        _CalendarTab(controller: c),
        _ReviewsTab(controller: c),
        _AdminMoreTab(controller: c),
      ];
    }

    final safeIdx = _index >= pages.length ? 0 : _index;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset('assets/images/attenix_symbol.png', height: 26, width: 26),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ATTENIX', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text('${role.shortCode} · ${c.activeDepartment}', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Permission matrix',
            onPressed: () => showPermissionMatrixSheet(context),
            icon: const Icon(Icons.shield_outlined),
          ),
          IconButton(
            tooltip: c.s.notifications,
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => NotificationsSheet(controller: c),
            ),
            icon: Badge(
              isLabelVisible: c.unreadNotificationCount > 0,
              label: Text('${c.unreadNotificationCount}'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          PopupMenuButton<UserRole>(
            tooltip: 'Switch role',
            icon: const Icon(Icons.switch_account_outlined),
            onSelected: (r) {
              setState(() => _index = 0);
              c.switchRole(r);
            },
            itemBuilder: (_) => c.authorizedRoles
                .map((r) => PopupMenuItem(value: r, child: Text(r.label)))
                .toList(),
          ),
        ],
      ),
      body: pages[safeIdx],
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIdx,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: destinations,
      ),
    );
  }
}

class _AdminOverviewTab extends StatelessWidget {
  final AttenixController controller;
  const _AdminOverviewTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final totalSubmitted = c.departments.fold<int>(0, (s, d) => s + d.firstPeriodSubmitted);
    final totalExpected = c.departments.fold<int>(0, (s, d) => s + d.firstPeriodTotal);
    final missing = totalExpected - totalSubmitted;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text(c.activeRole == UserRole.principal ? 'All departments' : '${c.activeDepartment} workspace',
                style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            DayOrderBadge(dayOrder: c.currentDayOrder),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Period I coverage', style: Theme.of(context).textTheme.labelSmall),
                      const SizedBox(height: 4),
                      Text('$totalSubmitted / $totalExpected',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AttenixColors.indigo, fontFeatures: AttenixTheme.tabular)),
                      Text('$missing missing registers', style: const TextStyle(fontSize: 12, color: AttenixColors.absent, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pending decisions', style: Theme.of(context).textTheme.labelSmall),
                      const SizedBox(height: 4),
                      Text('${c.requests.where((r) => r.status.contains('Pending')).length + c.accounts.where((a) => a.approvalStatus == 'Pending HOD Approval').length}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AttenixColors.late, fontFeatures: AttenixTheme.tabular)),
                      const Text('Requests & approvals', style: TextStyle(fontSize: 12, color: AttenixColors.mutedInk)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (!c.workingSaturdayConfirmed)
          Card(
            color: AttenixColors.lateBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AttenixColors.late.withValues(alpha: 0.4)),
            ),
            child: ListTile(
              leading: const Icon(Icons.event_available_outlined, color: AttenixColors.late),
              title: const Text('Working Saturday pending confirmation', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              subtitle: const Text('Confirming advances common order once (Saturday VI → Monday I).'),
              trailing: c.activeRole == UserRole.principal
                  ? ElevatedButton(
                      onPressed: c.confirmWorkingSaturday,
                      style: ElevatedButton.styleFrom(minimumSize: const Size(64, 38)),
                      child: const Text('Confirm'),
                    )
                  : const StatusChip(label: 'Provisional', icon: Icons.schedule_rounded, color: AttenixColors.late, outlined: true),
            ),
          ),
        const SizedBox(height: 16),
        Text('Department status', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...c.departments.map((d) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text('${d.name} (${d.degreeType})', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Period I: ${d.firstPeriodSubmitted}/${d.firstPeriodTotal} · HOD: ${d.assignedHod.isEmpty ? 'Unassigned' : d.assignedHod}'),
                trailing: d.missingRegisters > 0
                    ? StatusChip(label: '${d.missingRegisters} missing', icon: Icons.priority_high_rounded, color: AttenixColors.absent, backgroundColor: AttenixColors.absentBg)
                    : const StatusChip(label: 'Complete', icon: Icons.check_circle_rounded, color: AttenixColors.present, backgroundColor: AttenixColors.presentBg),
              ),
            )),
      ],
    );
  }
}

class _DepartmentsTab extends StatelessWidget {
  final AttenixController controller;
  const _DepartmentsTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final canManage = AttenixPermissions.canCreate('add_department', c.activeRole);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('Departments', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            if (canManage)
              ElevatedButton.icon(
                onPressed: () => showDepartmentSheet(context, c),
                style: ElevatedButton.styleFrom(minimumSize: const Size(48, 40)),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Authority: Super Admin & Principal. Missing registers are separate from absences.', style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 10),
        ...c.departments.map((d) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('${d.code} · ${d.name}', style: Theme.of(context).textTheme.titleMedium)),
                        StatusChip(label: d.degreeType, icon: Icons.school_outlined, color: AttenixColors.indigo, outlined: true),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${d.programmeName} · ${d.courseDuration} · ${d.numSemesters} semesters · ${d.sections} sections'),
                    Text('HOD: ${d.assignedHod.isEmpty ? 'Not assigned yet' : d.assignedHod}${d.departmentEmail.isNotEmpty ? ' · ${d.departmentEmail}' : ''}', style: Theme.of(context).textTheme.labelSmall),
                    if (canManage)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => showDepartmentSheet(context, c, existing: d),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Edit'),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final ok = await confirmDelete(context, 'Delete ${d.code}?', 'Remove department ${d.name}?');
                              if (ok) c.deleteDepartment(d.code);
                            },
                            style: TextButton.styleFrom(foregroundColor: AttenixColors.absent),
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: const Text('Delete'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _CalendarTab extends StatelessWidget {
  final AttenixController controller;
  const _CalendarTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final canConfirmSat = c.activeRole == UserRole.principal || c.activeRole == UserRole.superAdmin;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('Academic calendar', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            DayOrderBadge(dayOrder: c.currentDayOrder, compact: true),
          ],
        ),
        const SizedBox(height: 6),
        Text('Current date: ${c.todayDateLabel}', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Set active Day Order (I – VI)', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(6, (idx) {
                    final order = idx + 1;
                    const roman = ['I', 'II', 'III', 'IV', 'V', 'VI'];
                    final selected = c.currentDayOrder == order;
                    return ChoiceChip(
                      label: Text('Day ${roman[idx]}', style: TextStyle(fontWeight: FontWeight.w700, color: selected ? AttenixColors.ink : null)),
                      selected: selected,
                      selectedColor: AttenixColors.mint,
                      onSelected: (_) => c.updateDayOrder(order),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.event_available_outlined, color: AttenixColors.late),
            title: const Text('Working Saturday status', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(c.workingSaturdayConfirmed
                ? 'Confirmed · Advances common order once (V → VI; Monday → I)'
                : 'Provisional · Only Principal confirmation advances common order'),
            trailing: c.workingSaturdayConfirmed
                ? const StatusChip(label: 'Confirmed', icon: Icons.check_circle_rounded, color: AttenixColors.present)
                : (canConfirmSat
                    ? ElevatedButton(
                        onPressed: c.confirmWorkingSaturday,
                        style: ElevatedButton.styleFrom(minimumSize: const Size(64, 38)),
                        child: const Text('Confirm'),
                      )
                    : const StatusChip(label: 'Provisional', icon: Icons.schedule_rounded, color: AttenixColors.late, outlined: true)),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rotation rules', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text('• Monday–Friday advance Day Order I → VI once per confirmed working date.', style: TextStyle(fontSize: 13)),
                SizedBox(height: 2),
                Text('• Institutional holidays pause rotation.', style: TextStyle(fontSize: 13)),
                SizedBox(height: 2),
                Text('• Department closures exclude affected classes without pausing the common order.', style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AdminMoreTab extends StatelessWidget {
  final AttenixController controller;
  const _AdminMoreTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.manage_accounts_outlined, color: AttenixColors.indigo),
            title: const Text('Accounts & roles', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Manage faculty accounts, appoint DC, or approve proposals'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Accounts & roles')),
                  body: _AccountsTab(controller: c),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.shield_outlined, color: AttenixColors.indigo),
            title: const Text('Permission matrix', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('View creation, approval & disablement hierarchy'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showPermissionMatrixSheet(context),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.settings_outlined, color: AttenixColors.indigo),
            title: const Text('Profile & settings', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${c.userDisplayName} · ${c.apiStatusLabel}'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Profile & settings')),
                  body: ProfileTab(controller: c),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: c.signOut,
          icon: const Icon(Icons.logout_rounded),
          label: Text(c.s.logout),
        ),
      ],
    );
  }
}

class _TimetableEditorTab extends StatelessWidget {
  final AttenixController controller;
  const _TimetableEditorTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final canCreateClass = AttenixPermissions.canCreate('create_classes_sections', c.activeRole);
    final canAddStudent = AttenixPermissions.canCreate('add_students', c.activeRole);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('Classes & sessions (${c.sessions.length})', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            if (canCreateClass)
              ElevatedButton.icon(
                onPressed: () => showSessionSheet(context, c),
                style: ElevatedButton.styleFrom(minimumSize: const Size(48, 38)),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add class'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (c.sessions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  const Icon(Icons.class_outlined, size: 30, color: AttenixColors.mutedInk),
                  const SizedBox(height: 6),
                  const Text('No classes or sessions yet', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    canCreateClass ? 'Tap below to create your first class session.' : 'Waiting for HOD / DC to schedule classes.',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  if (canCreateClass) ...[
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () => showSessionSheet(context, c),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add first class / session'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ...c.sessions.map((s) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text('P${s.period} · ${s.classTitle} — ${s.subject}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text('${s.room} · ${s.facultyName} · ${s.timeRange}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Edit class',
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      onPressed: () => showSessionSheet(context, c, existing: s),
                    ),
                    IconButton(
                      tooltip: 'Delete class',
                      icon: const Icon(Icons.delete_outline, size: 18, color: AttenixColors.absent),
                      onPressed: () async {
                        final ok = await confirmDelete(context, 'Delete session?', 'Remove ${s.classTitle} (${s.subject})? Submitted/locked registers are protected.');
                        if (!ok) return;
                        final removed = c.deleteSession(s);
                        if (!removed && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Submitted/locked registers cannot be deleted.')));
                        }
                      },
                    ),
                  ],
                ),
              ),
            )),
        const SizedBox(height: 18),
        Row(
          children: [
            Text('Students (${c.allStudents.length})', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            if (canAddStudent) ...[
              OutlinedButton.icon(
                onPressed: () => showBulkStudentUploadSheet(context, c),
                style: OutlinedButton.styleFrom(minimumSize: const Size(48, 38), padding: const EdgeInsets.symmetric(horizontal: 10)),
                icon: const Icon(Icons.upload_file_outlined, size: 16),
                label: const Text('Bulk'),
              ),
              const SizedBox(width: 6),
              ElevatedButton.icon(
                onPressed: () => showStudentSheet(context, c),
                style: ElevatedButton.styleFrom(minimumSize: const Size(48, 38), padding: const EdgeInsets.symmetric(horizontal: 10)),
                icon: const Icon(Icons.person_add_outlined, size: 16),
                label: const Text('Add'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Showing only ${c.activeDepartment} (plus DA-approved departments). Other departments cannot view these students.',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        const SizedBox(height: 8),
        ...c.allStudents.map((st) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                title: Text('${st.regNo} · ${st.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${st.department} · Year ${st.year} · Sec ${st.section} · Sem ${st.currentSemester} · ${st.studentStatus}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Edit student',
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      onPressed: () => showStudentSheet(context, c, existing: st),
                    ),
                    if (AttenixPermissions.canDisable(c.activeRole, 'student'))
                      IconButton(
                        tooltip: 'Remove student',
                        icon: const Icon(Icons.delete_outline, size: 18, color: AttenixColors.absent),
                        onPressed: () async {
                          final ok = await confirmDelete(context, 'Remove student?', 'Remove ${st.name} (${st.regNo})?');
                          if (ok) c.deleteStudent(st.id);
                        },
                      ),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _AccountsTab extends StatelessWidget {
  final AttenixController controller;
  const _AccountsTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final canAddFaculty = AttenixPermissions.canCreate('add_faculty', c.activeRole);
    final isSa = c.activeRole == UserRole.superAdmin;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('Accounts & roles', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            if (isSa)
              ElevatedButton.icon(
                onPressed: () => showFacultySheet(context, c),
                style: ElevatedButton.styleFrom(minimumSize: const Size(48, 38)),
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('Add account'),
              )
            else if (canAddFaculty)
              ElevatedButton.icon(
                onPressed: () => showFacultySheet(context, c),
                style: ElevatedButton.styleFrom(minimumSize: const Size(48, 38)),
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: Text(c.activeRole == UserRole.departmentCoordinator ? 'Propose' : 'Add faculty'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'HOD & DC are appointed onto existing faculty accounts (no duplicates).',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        const SizedBox(height: 10),
        ...c.accounts.map((a) {
          final canDisable = AttenixPermissions.canDisable(c.activeRole, a.activeRole);
          final pendingApproval = a.approvalStatus == 'Pending HOD Approval';
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${a.fullName}${a.employeeId.isNotEmpty ? ' (${a.employeeId})' : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      StatusChip(
                        label: pendingApproval ? 'Pending HOD' : (a.isActive ? a.displayRoles : 'Disabled'),
                        icon: pendingApproval ? Icons.schedule_rounded : (a.isActive ? Icons.verified_user_outlined : Icons.block_outlined),
                        color: pendingApproval ? AttenixColors.late : (a.isActive ? AttenixColors.present : AttenixColors.absent),
                        outlined: pendingApproval,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${a.designation} · ${a.department} · ${a.identifier}${a.dob.isNotEmpty ? ' · DOB: ${a.dob}' : ''}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 2,
                    children: [
                      if (pendingApproval && (c.activeRole == UserRole.departmentAdmin || c.activeRole == UserRole.principal))
                        TextButton(
                          onPressed: () {
                            a.approvalStatus = 'Approved';
                            a.isActive = true;
                            c.updateAccount(a);
                          },
                          child: const Text('Approve'),
                        ),
                      TextButton(
                        onPressed: () => showAppointRoleDialog(context, c, a),
                        child: const Text('Appoint role'),
                      ),
                      if (a.roles.contains('departmentAdmin') && AttenixPermissions.canDisable(c.activeRole, 'departmentAdmin'))
                        TextButton(
                          onPressed: () async {
                            final ok = await confirmDelete(context, 'Remove DA/HOD role?', 'Remove DA privilege from ${a.fullName}? Their Faculty account and teaching history will be kept.');
                            if (ok) c.revokeRoleFromAccount(a, 'departmentAdmin');
                          },
                          child: const Text('Remove DA'),
                        ),
                      if (a.roles.contains('departmentCoordinator') && AttenixPermissions.canDisable(c.activeRole, 'departmentCoordinator'))
                        TextButton(
                          onPressed: () async {
                            final ok = await confirmDelete(context, 'Remove DC role?', 'Remove DC privilege from ${a.fullName}? Their Faculty account and teaching history will be kept.');
                            if (ok) c.revokeRoleFromAccount(a, 'departmentCoordinator');
                          },
                          child: const Text('Remove DC'),
                        ),
                      TextButton(
                        onPressed: () => showFacultySheet(context, c, existing: a),
                        child: const Text('Edit'),
                      ),
                      if (canDisable && a.isActive)
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: AttenixColors.absent),
                          onPressed: () async {
                            final ok = await confirmDelete(context, 'Disable account?', 'Disable ${a.fullName} (${a.displayRoles})? Existing history is preserved.');
                            if (ok) c.disableAccount(a);
                          },
                          child: const Text('Disable'),
                        )
                      else if (canDisable && !a.isActive)
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: AttenixColors.present),
                          onPressed: () => c.enableAccount(a),
                          child: const Text('Enable'),
                        ),
                      if (isSa && !a.roles.contains('superAdmin'))
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: AttenixColors.absent),
                          onPressed: () async {
                            final ok = await confirmDelete(context, 'Delete account?', 'Permanently delete ${a.fullName} (${a.identifier})? This cannot be undone.');
                            if (ok) c.deleteAccountPermanently(a);
                          },
                          child: const Text('Delete'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _ReviewsTab extends StatelessWidget {
  final AttenixController controller;
  const _ReviewsTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final isDc = c.activeRole == UserRole.departmentCoordinator;
    final isDa = c.activeRole == UserRole.departmentAdmin;
    final myDept = c.activeDepartment.trim().toUpperCase();
    final pendingFaculty = c.accounts.where((a) => a.approvalStatus == 'Pending HOD Approval').toList();
    final otherDepts = c.departments.where((d) => d.code.toUpperCase() != myDept).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.lock_outline_rounded, size: 18, color: AttenixColors.indigo),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Cross-department data access', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    if (otherDepts.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _showAccessRequestSheet(context, c, otherDepts),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Request'),
                      ),
                  ],
                ),
                Text(
                  'Applies to all departments. Other departments cannot view $myDept students unless the $myDept DA/HOD approves, or the $myDept DC enables specific years & classes.',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                if (c.accessGrants.isEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('No cross-department access requests yet.', style: TextStyle(fontSize: 12, color: AttenixColors.mutedInk)),
                ],
                ...c.accessGrants.map((g) {
                  final isTarget = g.targetDepartment.toUpperCase() == myDept;
                  final canApproveThis = (isDa || isDc) && isTarget;
                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${g.requesterDepartment} → ${g.targetDepartment} · ${g.requesterName}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ),
                            StatusChip(
                              label: g.status.toUpperCase(),
                              icon: g.status == 'approved' ? Icons.check_circle_rounded : Icons.schedule_rounded,
                              color: g.status == 'approved'
                                  ? AttenixColors.present
                                  : (g.status == 'pending' ? AttenixColors.late : AttenixColors.absent),
                              outlined: g.status != 'approved',
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('Scope: ${g.scopeLabel}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AttenixColors.indigo)),
                        if (g.reason.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(g.reason, style: const TextStyle(fontSize: 12)),
                        ],
                        if (canApproveThis && g.status == 'pending') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              ElevatedButton(
                                onPressed: () => _showApproveGrantSheet(context, c, g, requireScope: isDc && !isDa),
                                style: ElevatedButton.styleFrom(minimumSize: const Size(76, 36)),
                                child: Text(isDa ? 'Approve' : 'Enable classes'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => c.decideDepartmentAccess(g.id, 'rejected'),
                                style: OutlinedButton.styleFrom(minimumSize: const Size(76, 36)),
                                child: const Text('Reject'),
                              ),
                            ],
                          ),
                        ] else if (canApproveThis && g.status == 'approved') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              OutlinedButton(
                                onPressed: () => _showApproveGrantSheet(context, c, g, requireScope: isDc && !isDa),
                                style: OutlinedButton.styleFrom(minimumSize: const Size(76, 36)),
                                child: const Text('Edit scope'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => c.decideDepartmentAccess(g.id, 'revoked'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(76, 36),
                                  foregroundColor: AttenixColors.absent,
                                ),
                                child: const Text('Revoke'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        if (pendingFaculty.isNotEmpty) ...[
          Text('Faculty proposals (DC → HOD)', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...pendingFaculty.map((a) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text('${a.fullName} (${a.employeeId})', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${a.designation} · ${a.department} · ${a.identifier}'),
                  trailing: !isDc
                      ? ElevatedButton(
                          onPressed: () {
                            a.approvalStatus = 'Approved';
                            a.isActive = true;
                            c.updateAccount(a);
                          },
                          style: ElevatedButton.styleFrom(minimumSize: const Size(64, 38)),
                          child: const Text('Approve'),
                        )
                      : const StatusChip(label: 'Pending HOD', icon: Icons.schedule_rounded, color: AttenixColors.late, outlined: true),
                ),
              )),
          const SizedBox(height: 12),
        ],
        Text(isDc ? 'DC Verification queue' : 'HOD Approval queue', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('DC verifies evidence; HOD approves eligible requests. Self-approvals are blocked.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 10),
        ...c.requests.map((r) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r.type} · ${r.applicantName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${r.date} · ${r.periodLabel} · ${r.status}', style: Theme.of(context).textTheme.labelSmall),
                    const SizedBox(height: 6),
                    Text(r.reason),
                    const SizedBox(height: 10),
                    if (r.status != 'Approved' && r.status != 'Rejected' && r.status != 'Withdrawn')
                      Row(
                        children: [
                          ElevatedButton(
                            onPressed: () => c.reviewRequest(
                              r.id,
                              isDc ? 'Verified (Pending DA)' : 'Approved',
                              isDc ? 'Evidence checked by DC.' : 'Approved by HOD.',
                            ),
                            style: ElevatedButton.styleFrom(minimumSize: const Size(80, 40)),
                            child: Text(isDc ? 'Verify' : 'Approve'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => c.reviewRequest(r.id, 'Rejected', 'Insufficient evidence provided.'),
                            style: OutlinedButton.styleFrom(minimumSize: const Size(80, 40)),
                            child: const Text('Reject'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

void _showAccessRequestSheet(
  BuildContext context,
  AttenixController c,
  List<DepartmentSummary> otherDepts,
) {
  String selectedDept = otherDepts.first.code;
  final selectedYears = <String>{};
  final selectedSections = <String>{};
  final reasonCtrl = TextEditingController();
  const yearChoices = ['I', 'II', 'III', 'IV'];
  const sectionChoices = ['A', 'B', 'C', 'D'];
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Request department data access', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                'Applies to all departments. Target DA/HOD approves full/scoped access, or target DC can enable specific years & classes.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: selectedDept,
                decoration: const InputDecoration(labelText: 'Target department', border: OutlineInputBorder()),
                items: otherDepts
                    .map((d) => DropdownMenuItem(value: d.code, child: Text('${d.code} · ${d.name}')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => selectedDept = v);
                },
              ),
              const SizedBox(height: 12),
              const Text('Requested years (leave empty for all)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: yearChoices.map((y) {
                  final on = selectedYears.contains(y);
                  return FilterChip(
                    label: Text('Year $y'),
                    selected: on,
                    onSelected: (v) => setState(() => v ? selectedYears.add(y) : selectedYears.remove(y)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              const Text('Requested classes / sections (leave empty for all)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: sectionChoices.map((s) {
                  final on = selectedSections.contains(s);
                  return FilterChip(
                    label: Text('Class $s'),
                    selected: on,
                    onSelected: (v) => setState(() => v ? selectedSections.add(s) : selectedSections.remove(s)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Reason for access',
                  hintText: 'e.g. Interdepartmental combined class or event',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () async {
                  final err = await c.requestDepartmentAccess(
                    selectedDept,
                    reasonCtrl.text,
                    allowedYears: selectedYears.toList(),
                    allowedSections: selectedSections.toList(),
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(err ?? 'Request sent to $selectedDept DA/HOD & DC.')),
                  );
                },
                child: const Text('Send approval request'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void _showApproveGrantSheet(
  BuildContext context,
  AttenixController c,
  DepartmentAccessGrantModel grant, {
  required bool requireScope,
}) {
  final selectedYears = Set<String>.from(grant.allowedYears);
  final selectedSections = Set<String>.from(grant.allowedSections);
  String? errorMsg;
  const yearChoices = ['I', 'II', 'III', 'IV'];
  const sectionChoices = ['A', 'B', 'C', 'D'];
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              requireScope ? 'Enable specific years & classes' : 'Approve cross-department access',
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${grant.requesterName} (${grant.requesterDepartment}) → ${grant.targetDepartment}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            if (requireScope) ...[
              const SizedBox(height: 6),
              const Text(
                'As DC, select at least one specific year or class/section to enable.',
                style: TextStyle(fontSize: 12, color: AttenixColors.late, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 12),
            const Text('Allowed years', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: yearChoices.map((y) {
                final on = selectedYears.contains(y);
                return FilterChip(
                  label: Text('Year $y'),
                  selected: on,
                  onSelected: (v) => setState(() {
                    v ? selectedYears.add(y) : selectedYears.remove(y);
                    errorMsg = null;
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            const Text('Allowed classes / sections', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: sectionChoices.map((s) {
                final on = selectedSections.contains(s);
                return FilterChip(
                  label: Text('Class $s'),
                  selected: on,
                  onSelected: (v) => setState(() {
                    v ? selectedSections.add(s) : selectedSections.remove(s);
                    errorMsg = null;
                  }),
                );
              }).toList(),
            ),
            if (errorMsg != null) ...[
              const SizedBox(height: 8),
              Text(errorMsg!, style: const TextStyle(fontSize: 12, color: AttenixColors.absent, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: () async {
                if (requireScope && selectedYears.isEmpty && selectedSections.isEmpty) {
                  setState(() => errorMsg = 'Select at least one year or class/section.');
                  return;
                }
                final err = await c.decideDepartmentAccess(
                  grant.id,
                  'approved',
                  allowedYears: selectedYears.toList(),
                  allowedSections: selectedSections.toList(),
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(err ?? 'Access enabled for ${grant.requesterName}.')),
                );
              },
              child: Text(requireScope ? 'Enable selected scope' : 'Approve & save scope'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SuperAdminSystemTab extends StatelessWidget {
  final AttenixController controller;
  const _SuperAdminSystemTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: Icon(controller.apiConnected ? Icons.check_circle_rounded : Icons.cloud_queue_rounded,
                color: controller.apiConnected ? AttenixColors.present : AttenixColors.late),
            title: const Text('API health & Neon DB', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(controller.apiStatusLabel),
            trailing: TextButton(onPressed: () => controller.refreshFromServer(), child: const Text('Sync')),
          ),
        ),
        const SizedBox(height: 10),
        const Card(
          child: ListTile(
            leading: Icon(Icons.backup_outlined, color: AttenixColors.indigo),
            title: Text('Encrypted backup & restore test', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Last isolated restore verified: 120 registers, 14 attachments reconciled'),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.shield_outlined, color: AttenixColors.indigo),
            title: const Text('Account permission matrix & hierarchy', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('View creation, approval & disablement rules'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showPermissionMatrixSheet(context),
          ),
        ),
      ],
    );
  }
}

class _AuditTab extends StatelessWidget {
  final AttenixController controller;
  const _AuditTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Audit history', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...controller.auditEvents.map((e) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.history_rounded, size: 18),
                title: Text(e, style: const TextStyle(fontSize: 13)),
              ),
            )),
      ],
    );
  }
}
