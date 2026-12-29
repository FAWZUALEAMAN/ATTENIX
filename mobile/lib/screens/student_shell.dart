import 'package:material_ui/material_ui.dart';
import '../data/attenix_repository.dart';
import '../models/attenix_models.dart';
import '../theme/attenix_theme.dart';
import '../widgets/attenix_components.dart';
import 'faculty_shell.dart';
import 'notifications_sheet.dart';

class StudentShell extends StatefulWidget {
  final AttenixController controller;
  const StudentShell({super.key, required this.controller});

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final pages = [
      _StudentHomeTab(controller: c),
      _StudentAttendanceTab(controller: c),
      _StudentAcademicsTab(controller: c),
      _StudentRequestsTab(controller: c),
      ProfileTab(controller: c),
    ];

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
                Text('Student · III BCA A', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.notifications,
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => NotificationsSheet(controller: c),
              );
            },
            icon: Badge(
              isLabelVisible: c.unreadNotificationCount > 0,
              label: Text('${c.unreadNotificationCount}'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          PopupMenuButton<UserRole>(
            tooltip: 'Switch role',
            icon: const Icon(Icons.switch_account_outlined),
            onSelected: c.switchRole,
            itemBuilder: (_) => c.authorizedRoles
                .map((r) => PopupMenuItem(value: r, child: Text(r.label)))
                .toList(),
          ),
        ],
      ),
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: s.navHome),
          NavigationDestination(icon: const Icon(Icons.fact_check_outlined), selectedIcon: const Icon(Icons.fact_check_rounded), label: s.navAttendance),
          NavigationDestination(icon: const Icon(Icons.calendar_month_outlined), selectedIcon: const Icon(Icons.calendar_month_rounded), label: s.navAcademics),
          NavigationDestination(icon: const Icon(Icons.assignment_outlined), selectedIcon: const Icon(Icons.assignment_rounded), label: s.navRequests),
          NavigationDestination(icon: const Icon(Icons.person_outline_rounded), selectedIcon: const Icon(Icons.person_rounded), label: s.navProfile),
        ],
      ),
    );
  }
}

class _StudentHomeTab extends StatelessWidget {
  final AttenixController controller;
  const _StudentHomeTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.todayDateLabel, style: Theme.of(context).textTheme.bodyMedium),
                Text('Arjun Karthik', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            const Spacer(),
            DayOrderBadge(dayOrder: c.currentDayOrder),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [AttenixColors.ink, AttenixColors.indigo],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StatusChip(
                label: 'Present (Period I)',
                icon: Icons.check_circle_rounded,
                color: AttenixColors.ink,
                backgroundColor: AttenixColors.mint,
              ),
              const SizedBox(height: 12),
              const Text(
                'Today\'s attendance recorded',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Source: Period I · Data Structures · Refreshed ${c.lastSyncLabel}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: c.s.effectiveAttendance,
                value: '86.67%',
                subtitle: '78 / 90 resolved days',
                color: AttenixColors.indigo,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                title: c.s.physicalAttendance,
                value: '88.89%',
                subtitle: '80 credited · 2 ded.',
                color: AttenixColors.present,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('Today\'s 5-period timeline', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        ...c.sessions.map((s) {
          final isP1 = s.period == 1;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: isP1 ? AttenixColors.presentBg : AttenixColors.unmarkedBg,
                child: Text(
                  'P${s.period}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: isP1 ? AttenixColors.present : AttenixColors.ink,
                    fontFeatures: AttenixTheme.tabular,
                  ),
                ),
              ),
              title: Text(s.subject, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${s.timeRange} · ${s.facultyName}'),
              trailing: StatusChip(
                label: isP1 ? 'Present' : 'P* ref',
                icon: isP1 ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                color: isP1 ? AttenixColors.present : AttenixColors.mutedInk,
                outlined: !isP1,
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _StudentAttendanceTab extends StatelessWidget {
  final AttenixController controller;
  const _StudentAttendanceTab({required this.controller});

  void _showCalculationSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How is this calculated?', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            const _CalcRow('Resolved eligible working days', '90'),
            const _CalcRow('Physically attended & credited days', '80'),
            const _CalcRow('Qualifying late arrivals (semester)', '7'),
            const _CalcRow('Deductions (every 3rd late = −1 day)', '−2'),
            const _CalcRow('Late count carried forward', '1'),
            const Divider(height: 18),
            const _CalcRow('Effective days (80 − 2)', '78', bold: true),
            const _CalcRow('Effective percentage', '86.67%', bold: true),
            const SizedBox(height: 12),
            Text(
              'Note: Shortage thresholds, eligibility alerts and predictions are disabled per institutional policy.',
              style: Theme.of(ctx).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Effective vs Physical', style: Theme.of(context).textTheme.titleMedium),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _showCalculationSheet(context),
                      icon: const Icon(Icons.help_outline_rounded, size: 17),
                      label: const Text('Breakdown'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  '78 effective / 90 resolved = 86.67%  ·  2 late deductions  ·  1 carried',
                  style: TextStyle(fontWeight: FontWeight.w700, fontFeatures: AttenixTheme.tabular),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Late triple groups: (Jan 05, Jan 20, Feb 04 → −1) · (Feb 18, Mar 02, Mar 14 → −1) · Carried: (Mar 27)',
                  style: TextStyle(fontSize: 12.5, color: AttenixColors.mutedInk),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Subject attendance & coverage', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Text('Recording coverage is always displayed separately from subject percentage.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 10),
        ...c.studentSubjects.map((sub) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text('${sub.code} · ${sub.name}', style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text(
                          sub.subjectPct,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AttenixColors.indigo, fontFeatures: AttenixTheme.tabular),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${sub.attended}/${sub.recorded} attended · ${sub.coverageSummary}', style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _StudentAcademicsTab extends StatelessWidget {
  final AttenixController controller;
  const _StudentAcademicsTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Six-day timetable rotation', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DayOrderBadge(dayOrder: 1, compact: true),
            DayOrderBadge(dayOrder: 2, compact: true),
            DayOrderBadge(dayOrder: 3, compact: true),
            DayOrderBadge(dayOrder: 4, compact: true),
            DayOrderBadge(dayOrder: 5, compact: true),
            DayOrderBadge(dayOrder: 6, provisional: true, compact: true),
          ],
        ),
        const SizedBox(height: 16),
        Text('Academic calendar legend', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('• Mon–Fri: Normal institutional working days advancing Day Order I → VI.'),
                SizedBox(height: 4),
                Text('• Institution holidays pause the rotation.'),
                SizedBox(height: 4),
                Text('• Working Saturday: Provisional until Principal confirms.'),
                SizedBox(height: 4),
                Text('• Future attendance dates remain blank.'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StudentRequestsTab extends StatelessWidget {
  final AttenixController controller;
  const _StudentRequestsTab({required this.controller});

  void _openNewRequest(BuildContext context) {
    String type = 'Attendance Correction';
    final reasonCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: StatefulBuilder(
          builder: (ctx, setStateSheet) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('New request', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Request type'),
                items: const [
                  DropdownMenuItem(value: 'Leave', child: Text('Leave')),
                  DropdownMenuItem(value: 'Medical Leave', child: Text('Medical Leave')),
                  DropdownMenuItem(value: 'On-Duty (OD)', child: Text('On-Duty (OD)')),
                  DropdownMenuItem(value: 'Early Exit', child: Text('Early Exit')),
                  DropdownMenuItem(value: 'Attendance Correction', child: Text('Attendance Correction')),
                  DropdownMenuItem(value: 'Late Exemption', child: Text('Late Exemption')),
                  DropdownMenuItem(value: 'Grievance', child: Text('Grievance')),
                ],
                onChanged: (v) => setStateSheet(() => type = v ?? type),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Reason & supporting note'),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () {
                  controller.submitStudentRequest(
                    type: type,
                    date: controller.todayDateLabel,
                    periodLabel: 'Period I',
                    reason: reasonCtrl.text.trim().isEmpty ? 'Submitted via ATTENIX app' : reasonCtrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Submit request'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('My requests', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            ElevatedButton.icon(
              onPressed: () => _openNewRequest(context),
              style: ElevatedButton.styleFrom(minimumSize: const Size(48, 40)),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...c.requests.map((r) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text('${r.type} · ${r.date}', style: const TextStyle(fontWeight: FontWeight.w800))),
                        StatusChip(
                          label: r.status,
                          icon: r.status == 'Approved' ? Icons.check_circle_rounded : Icons.schedule_rounded,
                          color: r.status == 'Approved'
                              ? AttenixColors.present
                              : (r.status == 'Rejected' || r.status == 'Withdrawn' ? AttenixColors.absent : AttenixColors.od),
                          outlined: r.status.startsWith('Pending'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(r.reason, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 6),
                    Text(r.timeline.last, style: Theme.of(context).textTheme.labelSmall),
                    if (r.status.startsWith('Pending') || r.status == 'Withdrawn')
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (r.status.startsWith('Pending'))
                            TextButton(
                              onPressed: () {
                                String editType = r.type;
                                final reasonCtrl = TextEditingController(text: r.reason);
                                showModalBottomSheet<void>(
                                  context: context,
                                  isScrollControlled: true,
                                  showDragHandle: true,
                                  builder: (ctx) => Padding(
                                    padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
                                    child: StatefulBuilder(
                                      builder: (ctx, setS) => Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          Text('Edit request', style: Theme.of(ctx).textTheme.titleLarge),
                                          const SizedBox(height: 12),
                                          DropdownButtonFormField<String>(
                                            initialValue: editType,
                                            decoration: const InputDecoration(labelText: 'Request type'),
                                            items: const [
                                              DropdownMenuItem(value: 'Leave', child: Text('Leave')),
                                              DropdownMenuItem(value: 'Medical Leave', child: Text('Medical Leave')),
                                              DropdownMenuItem(value: 'On-Duty (OD)', child: Text('On-Duty (OD)')),
                                              DropdownMenuItem(value: 'Early Exit', child: Text('Early Exit')),
                                              DropdownMenuItem(value: 'Attendance Correction', child: Text('Attendance Correction')),
                                              DropdownMenuItem(value: 'Late Exemption', child: Text('Late Exemption')),
                                              DropdownMenuItem(value: 'Grievance', child: Text('Grievance')),
                                            ],
                                            onChanged: (v) => setS(() => editType = v ?? editType),
                                          ),
                                          const SizedBox(height: 12),
                                          TextField(controller: reasonCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Reason')),
                                          const SizedBox(height: 12),
                                          ElevatedButton(
                                            onPressed: () {
                                              c.updateRequest(r.id, type: editType, reason: reasonCtrl.text.trim());
                                              Navigator.pop(ctx);
                                            },
                                            child: const Text('Save changes'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                              child: const Text('Edit'),
                            ),
                          if (r.status.startsWith('Pending'))
                            TextButton(
                              onPressed: () => c.withdrawRequest(r.id),
                              child: const Text('Withdraw'),
                            ),
                          TextButton(
                            onPressed: () => c.deleteRequest(r.id),
                            style: TextButton.styleFrom(foregroundColor: AttenixColors.absent),
                            child: const Text('Delete'),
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

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final Color color;
  const _MetricCard({required this.title, required this.value, required this.subtitle, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color, fontFeatures: AttenixTheme.tabular)),
            const SizedBox(height: 2),
            Text(subtitle, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

class _CalcRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _CalcRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w400)),
          Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontFeatures: AttenixTheme.tabular)),
        ],
      ),
    );
  }
}
