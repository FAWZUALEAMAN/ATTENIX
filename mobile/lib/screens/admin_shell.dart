import 'package:material_ui/material_ui.dart';
import '../data/attenix_repository.dart';
import '../models/attenix_models.dart';
import '../theme/attenix_theme.dart';
import '../widgets/attenix_components.dart';
import 'faculty_shell.dart';
import 'notifications_sheet.dart';

/// Adaptive workspace for Principal, Department Admin (HOD),
/// Department Coordinator (DC), and Super Admin (SA).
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
        NavigationDestination(icon: Icon(Icons.sync_outlined), label: 'Jobs'),
        NavigationDestination(icon: Icon(Icons.policy_outlined), label: 'Audit'),
        NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
      ];
      pages = [
        _SuperAdminSystemTab(controller: c),
        _SuperAdminAccountsTab(controller: c),
        _SuperAdminJobsTab(controller: c),
        _AuditTab(controller: c),
        ProfileTab(controller: c),
      ];
    } else if (role == UserRole.principal) {
      destinations = const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Overview'),
        NavigationDestination(icon: Icon(Icons.account_balance_outlined), label: 'Departments'),
        NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Calendar'),
        NavigationDestination(icon: Icon(Icons.assessment_outlined), label: 'Reports'),
        NavigationDestination(icon: Icon(Icons.more_horiz_rounded), label: 'More'),
      ];
      pages = [
        _AdminOverviewTab(controller: c),
        _DepartmentsTab(controller: c),
        _CalendarTab(controller: c),
        _AuditTab(controller: c),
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
        ProfileTab(controller: c),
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
                      Text('${c.requests.where((r) => r.status.contains('Pending')).length}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AttenixColors.late, fontFeatures: AttenixTheme.tabular)),
                      const Text('Requests & conflicts', style: TextStyle(fontSize: 12, color: AttenixColors.mutedInk)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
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
                title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Period I: ${d.firstPeriodSubmitted}/${d.firstPeriodTotal} · Missing: ${d.missingRegisters} · Confirmed present: ${d.confirmedPresentPct}%'),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: controller.departments
          .map((d) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.name, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text('Sections: ${d.sections} · Pending requests: ${d.pendingRequests} · Confirmed attendance: ${d.confirmedPresentPct}%'),
                      const SizedBox(height: 4),
                      Text('Missing registers are tracked separately from confirmed absences.', style: Theme.of(context).textTheme.labelSmall),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }
}

class _CalendarTab extends StatelessWidget {
  final AttenixController controller;
  const _CalendarTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Academic calendar controls', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            title: const Text('Fri 02 Jan · Day Order V', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Confirmed working day'),
            trailing: const DayOrderBadge(dayOrder: 5, compact: true),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            title: const Text('Sat 03 Jan · Working Saturday', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(c.workingSaturdayConfirmed
                ? 'Confirmed by Principal · Advances common order to VI once'
                : 'Provisional · Only Principal confirmation advances common order'),
            trailing: DayOrderBadge(dayOrder: 6, provisional: !c.workingSaturdayConfirmed, compact: true),
          ),
        ),
        const SizedBox(height: 8),
        const Card(
          child: ListTile(
            title: Text('Mon 05 Jan · Next Working Day', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Advances to Day Order I after confirmed Saturday VI'),
            trailing: DayOrderBadge(dayOrder: 1, compact: true),
          ),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('6 × 5 Timetable editor & combined classes', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Text('Same-year merged sections share one session ID, room, and teacher workload period with separate section rosters.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Day Order')),
                DataColumn(label: Text('P1')),
                DataColumn(label: Text('P2')),
                DataColumn(label: Text('P3')),
                DataColumn(label: Text('P4')),
                DataColumn(label: Text('P5')),
              ],
              rows: List.generate(6, (i) {
                final roman = ['I', 'II', 'III', 'IV', 'V', 'VI'][i];
                return DataRow(cells: [
                  DataCell(Text('DO $roman', style: const TextStyle(fontWeight: FontWeight.w800))),
                  const DataCell(Text('DS · 204')),
                  DataCell(Text(i == 3 ? 'ML A+B*' : 'Cloud · L1')),
                  const DataCell(Text('Stats · 108')),
                  const DataCell(Text('Tamil · 202')),
                  const DataCell(Text('Soft Skills')),
                ]);
              }),
            ),
          ),
        ),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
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

class _SuperAdminSystemTab extends StatelessWidget {
  final AttenixController controller;
  const _SuperAdminSystemTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        Card(
          child: ListTile(
            leading: Icon(Icons.check_circle_rounded, color: AttenixColors.present),
            title: Text('API health · OK', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Asia/Kolkata college dates · UTC audit storage'),
          ),
        ),
        SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: Icon(Icons.backup_outlined, color: AttenixColors.indigo),
            title: Text('Encrypted backup & restore test', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Last isolated restore verified: 120 registers, 14 attachments reconciled'),
          ),
        ),
      ],
    );
  }
}

class _SuperAdminAccountsTab extends StatelessWidget {
  final AttenixController controller;
  const _SuperAdminAccountsTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        Card(child: ListTile(title: Text('Dr. Lakshmi Narayanan (Principal)'), subtitle: Text('Active · MFA ready · All Departments'))),
        SizedBox(height: 8),
        Card(child: ListTile(title: Text('Dr. Senthil Kumar (HOD · BCA)'), subtitle: Text('Active · Dept Admin scope'))),
        SizedBox(height: 8),
        Card(child: ListTile(title: Text('Dr. Kavitha Sundaram (Faculty)'), subtitle: Text('Active · Shared BCA/CS teaching grant'))),
      ],
    );
  }
}

class _SuperAdminJobsTab extends StatelessWidget {
  final AttenixController controller;
  const _SuperAdminJobsTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            title: const Text('Offline sync queue', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${controller.queuedCount} queued registers awaiting upload'),
            trailing: ElevatedButton(
              onPressed: controller.syncQueuedRegisters,
              style: ElevatedButton.styleFrom(minimumSize: const Size(64, 38)),
              child: const Text('Retry'),
            ),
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
