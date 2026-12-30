import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../data/attenix_repository.dart';
import '../models/attenix_models.dart';
import '../theme/attenix_theme.dart';
import '../widgets/attenix_components.dart';
import 'crud_sheets.dart';
import 'notifications_sheet.dart';
import 'take_attendance_screen.dart';

class FacultyShell extends StatefulWidget {
  final AttenixController controller;
  const FacultyShell({super.key, required this.controller});

  @override
  State<FacultyShell> createState() => _FacultyShellState();
}

class _FacultyShellState extends State<FacultyShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final pages = [
      _FacultyTodayTab(controller: c),
      _FacultyClassesTab(controller: c),
      _FacultyDiaryTab(controller: c),
      _FacultyReportsTab(controller: c),
      ProfileTab(controller: c),
    ];

    return Scaffold(
      appBar: _buildRoleAppBar(context, c),
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.today_outlined), selectedIcon: const Icon(Icons.today_rounded), label: s.navToday),
          NavigationDestination(icon: const Icon(Icons.groups_outlined), selectedIcon: const Icon(Icons.groups_rounded), label: s.navClasses),
          NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book_rounded), label: s.navDiary),
          NavigationDestination(icon: const Icon(Icons.assessment_outlined), selectedIcon: const Icon(Icons.assessment_rounded), label: s.navReports),
          NavigationDestination(icon: const Icon(Icons.person_outline_rounded), selectedIcon: const Icon(Icons.person_rounded), label: s.navProfile),
        ],
      ),
    );
  }
}

PreferredSizeWidget _buildRoleAppBar(BuildContext context, AttenixController c) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return AppBar(
    titleSpacing: 16,
    title: Row(
      children: [
        Image.asset('assets/images/attenix_symbol.png', height: 26, width: 26),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ATTENIX', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
            Text('${c.activeRole.shortCode} · ${c.activeDepartment}', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ],
    ),
    actions: [
      IconButton(
        tooltip: c.isOffline ? 'Go online' : 'Simulate offline mode',
        onPressed: c.toggleOffline,
        icon: Icon(
          c.isOffline ? Icons.cloud_off_rounded : Icons.cloud_done_outlined,
          color: c.isOffline ? AttenixColors.late : null,
        ),
      ),
      IconButton(
        tooltip: c.s.notifications,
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
          child: Icon(Icons.notifications_outlined, color: isDark ? AttenixColors.darkText : AttenixColors.ink),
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
  );
}

class _FacultyTodayTab extends StatelessWidget {
  final AttenixController controller;
  const _FacultyTodayTab({required this.controller});

  String _actionLabelFor(SessionModel s) {
    switch (s.submissionState) {
      case SubmissionState.draft:
        return controller.s.resumeDraft;
      case SubmissionState.queuedOffline:
        return controller.s.viewQueued;
      case SubmissionState.submitted:
      case SubmissionState.locked:
        return controller.s.viewSubmitted;
      default:
        return controller.s.takeAttendance;
    }
  }

  void _openRegister(BuildContext context, SessionModel session) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TakeAttendanceScreen(controller: controller, session: session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final active = c.activeSession;
    final pendingMandatory = c.sessions
        .where((e) => e.isMandatory && e.submissionState != SubmissionState.submitted && e.submissionState != SubmissionState.locked)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        OfflineBanner(
          isOffline: c.isOffline,
          queuedCount: c.queuedCount,
          lastSync: c.lastSyncLabel,
          onSync: c.syncQueuedRegisters,
        ),
        if (c.isOffline || c.queuedCount > 0) const SizedBox(height: 12),
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.todayDateLabel, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(c.userDisplayName, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            const Spacer(),
            DayOrderBadge(dayOrder: c.currentDayOrder),
          ],
        ),
        const SizedBox(height: 16),
        PeriodStrip(
          sessions: c.sessions,
          selectedPeriod: c.selectedPeriod,
          onSelect: c.selectPeriod,
        ),
        const SizedBox(height: 16),
        if (active == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(Icons.event_busy_outlined, size: 32, color: AttenixColors.mutedInk),
                  SizedBox(height: 8),
                  Text('No classes scheduled yet', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  SizedBox(height: 4),
                  Text('Ask your HOD or DC to add classes & sessions.', style: TextStyle(color: AttenixColors.mutedInk, fontSize: 13)),
                ],
              ),
            ),
          )
        else
          HeroSessionCard(
            session: active,
            actionLabel: _actionLabelFor(active),
            onAction: () => _openRegister(context, active),
          ),
        if (pendingMandatory.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            color: AttenixColors.absentBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AttenixColors.absent.withValues(alpha: 0.35)),
            ),
            child: ListTile(
              onTap: () {
                c.selectPeriod(pendingMandatory.first.period);
                _openRegister(context, pendingMandatory.first);
              },
              leading: const Icon(Icons.priority_high_rounded, color: AttenixColors.absent),
              title: Text(
                c.s.pendingPeriodI,
                style: const TextStyle(fontWeight: FontWeight.w800, color: AttenixColors.absent, fontSize: 14),
              ),
              subtitle: Text(
                '${pendingMandatory.first.classTitle} · ${pendingMandatory.first.subject} (Mandatory daily source)',
                style: const TextStyle(color: AttenixColors.ink, fontSize: 12.5),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, color: AttenixColors.absent),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(c.s.upcomingClasses, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        ...c.sessions.map((sess) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                onTap: () {
                  c.selectPeriod(sess.period);
                  _openRegister(context, sess);
                },
                leading: CircleAvatar(
                  backgroundColor: sess.period == c.selectedPeriod
                      ? AttenixColors.mint
                      : AttenixColors.indigo.withValues(alpha: 0.1),
                  child: Text(
                    'P${sess.period}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AttenixColors.ink,
                      fontSize: 13,
                      fontFeatures: AttenixTheme.tabular,
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        sess.classTitle,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (sess.isSubstitute) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AttenixColors.odBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('Substitute', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AttenixColors.od)),
                      ),
                    ],
                  ],
                ),
                subtitle: Text('${sess.subject} · ${sess.room} · ${sess.timeRange}'),
                trailing: StatusChip.forSubmission(sess.submissionState),
              ),
            )),
      ],
    );
  }
}

class _FacultyClassesTab extends StatelessWidget {
  final AttenixController controller;
  const _FacultyClassesTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Assigned classes & merged sections', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('Home department plus explicitly dated external teaching assignments.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
        ...controller.sessions.map((s) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text('${s.classTitle} — ${s.subject}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${s.department} · ${s.totalCount} students · ${s.isCombined ? 'Shared session (1 workload period)' : 'Regular slot'}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Edit session details',
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: () => showSessionSheet(context, controller, existing: s),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => TakeAttendanceScreen(controller: controller, session: s)),
                      ),
                      style: ElevatedButton.styleFrom(minimumSize: const Size(64, 38)),
                      child: const Text('Open'),
                    ),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _FacultyDiaryTab extends StatelessWidget {
  final AttenixController controller;
  const _FacultyDiaryTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Teaching diary', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('Tracks actual subject taught, topics covered, and N/A activity trainers separately from scheduled timetable.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
        ...controller.sessions.map((s) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Period ${s.period} · ${s.classTitle}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(s.activityType, style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Scheduled: ${s.subject}', style: Theme.of(context).textTheme.bodyMedium),
                    Text('Topic: ${s.topic.isEmpty ? 'Not recorded yet' : s.topic}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _FacultyReportsTab extends StatefulWidget {
  final AttenixController controller;
  const _FacultyReportsTab({required this.controller});

  @override
  State<_FacultyReportsTab> createState() => _FacultyReportsTabState();
}

class _FacultyReportsTabState extends State<_FacultyReportsTab> {
  bool _allFivePeriods = false;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('Students (${widget.controller.allStudents.length})', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: () => showBulkStudentUploadSheet(context, widget.controller),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 36), padding: const EdgeInsets.symmetric(horizontal: 10)),
              icon: const Icon(Icons.upload_file_outlined, size: 16),
              label: const Text('Bulk'),
            ),
            const SizedBox(width: 6),
            ElevatedButton.icon(
              onPressed: () => showStudentSheet(context, widget.controller),
              style: ElevatedButton.styleFrom(minimumSize: const Size(48, 36), padding: const EdgeInsets.symmetric(horizontal: 10)),
              icon: const Icon(Icons.person_add_outlined, size: 16),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Register preview & export', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Text('Monthly reports default to First period only. Unmarked conducted periods show P* reference.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('First period only')),
            ButtonSegment(value: true, label: Text('All five periods')),
          ],
          selected: {_allFivePeriods},
          onSelectionChanged: (v) => setState(() => _allFivePeriods = v.first),
        ),
        const SizedBox(height: 12),
        if (widget.controller.allStudents.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text('No student records available for report preview yet.')),
            ),
          )
        else
          Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  const DataColumn(label: Text('Reg No')),
                  const DataColumn(label: Text('Name')),
                  if (!_allFivePeriods) const DataColumn(label: Text('P1')),
                  if (_allFivePeriods) ...const [
                    DataColumn(label: Text('P1')),
                    DataColumn(label: Text('P2')),
                    DataColumn(label: Text('P3')),
                    DataColumn(label: Text('P4')),
                    DataColumn(label: Text('P5')),
                  ],
                  const DataColumn(label: Text('Eff. %')),
                ],
                rows: widget.controller.allStudents.take(20).map((st) {
                  return DataRow(cells: [
                    DataCell(Text(st.regNo)),
                    DataCell(Text(st.name)),
                    if (!_allFivePeriods) const DataCell(Text('NM')),
                    if (_allFivePeriods) ...const [
                      DataCell(Text('NM')),
                      DataCell(Text('NM')),
                      DataCell(Text('NM')),
                      DataCell(Text('NM')),
                      DataCell(Text('NM')),
                    ],
                    const DataCell(Text('N/A')),
                  ]);
                }).toList(),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Text('${widget.controller.s.refLegend} · NM = No Period I mark · C = Cancelled', style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('PDF export job queued (scope verified on server).')),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Export PDF'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Excel workbook export job queued.')),
                  );
                },
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text('Export Excel'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class ProfileTab extends StatelessWidget {
  final AttenixController controller;
  const ProfileTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
                    _buildProfileAvatar(c),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.userDisplayName, style: Theme.of(context).textTheme.titleMedium),
                          if (c.userUsername.isNotEmpty && c.userUsername != c.userDisplayName)
                            Text('@${c.userUsername}', style: Theme.of(context).textTheme.labelSmall),
                          Text('${c.activeRole.label} · ${c.activeDepartment}', style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    if (c.activeRole != UserRole.superAdmin)
                      IconButton(
                        tooltip: 'Edit profile',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _showEditProfileSheet(context, c),
                      ),
                  ],
                ),
                if (c.userBio.isNotEmpty || c.userMobile.isNotEmpty || c.userAddress.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  if (c.userBio.isNotEmpty) Text(c.userBio, style: Theme.of(context).textTheme.bodySmall),
                  if (c.userMobile.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Mobile: ${c.userMobile}', style: Theme.of(context).textTheme.labelSmall),
                    ),
                  if (c.userAddress.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text('Address: ${c.userAddress}', style: Theme.of(context).textTheme.labelSmall),
                    ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.translate_rounded),
                title: Text(c.s.language),
                subtitle: Text(c.s.isTamil ? 'தமிழ் (Tamil)' : 'English'),
                value: c.s.isTamil,
                onChanged: (_) => c.toggleLanguage(),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: Icon(isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
                title: Text(c.s.theme),
                subtitle: Text(isDark ? 'Dark theme' : 'Light theme'),
                value: isDark,
                onChanged: (_) => c.toggleTheme(),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.cloud_off_rounded),
                title: const Text('Offline simulation mode'),
                subtitle: Text(c.isOffline ? 'Submits seal locally and queue' : 'Online · Last sync ${c.lastSyncLabel}'),
                value: c.isOffline,
                onChanged: (_) => c.toggleOffline(),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  c.apiConnected ? Icons.cloud_done_rounded : Icons.cloud_queue_rounded,
                  color: c.apiConnected ? AttenixColors.present : AttenixColors.mutedInk,
                ),
                title: const Text('Server connection', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(c.apiStatusLabel),
                trailing: TextButton(
                  onPressed: c.isSyncing || c.isOffline ? null : () => c.refreshFromServer(),
                  child: Text(c.isSyncing ? 'Syncing…' : 'Sync'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(Icons.policy_outlined, color: AttenixColors.indigo),
            title: const Text('Institutional policy note', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(c.s.policyBanner),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: c.signOut,
          icon: const Icon(Icons.logout_rounded),
          label: Text(c.s.logout),
        ),
      ],
    );
  }
}

Widget _buildProfileAvatar(AttenixController c) {
  final raw = c.userProfileImage.trim();
  if (raw.startsWith('data:image/')) {
    try {
      final comma = raw.indexOf(',');
      if (comma != -1) {
        final bytes = base64Decode(raw.substring(comma + 1));
        return CircleAvatar(
          radius: 26,
          backgroundImage: MemoryImage(bytes),
          backgroundColor: AttenixColors.indigo,
        );
      }
    } catch (_) {}
  }
  if (raw.startsWith('http://') || raw.startsWith('https://')) {
    return CircleAvatar(
      radius: 26,
      backgroundImage: NetworkImage(raw),
      backgroundColor: AttenixColors.indigo,
    );
  }
  return CircleAvatar(
    radius: 26,
    backgroundColor: AttenixColors.indigo,
    child: Text(c.activeRole.shortCode, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
  );
}

void _showEditProfileSheet(BuildContext context, AttenixController c) {
  final usernameCtrl = TextEditingController(text: c.userUsername);
  final nameCtrl = TextEditingController(text: c.userDisplayName);
  final tamilCtrl = TextEditingController(text: c.userTamilName);
  final mobileCtrl = TextEditingController(text: c.userMobile);
  final emailCtrl = TextEditingController(text: c.userEmail);
  final addressCtrl = TextEditingController(text: c.userAddress);
  final bioCtrl = TextEditingController(text: c.userBio);
  final imgCtrl = TextEditingController(
    text: c.userProfileImage.startsWith('data:') ? '' : c.userProfileImage,
  );
  final currPwCtrl = TextEditingController();
  final newPwCtrl = TextEditingController();
  bool saving = false;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit profile', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 10),
              TextField(
                controller: imgCtrl,
                decoration: const InputDecoration(
                  labelText: 'Profile image URL (optional)',
                  hintText: 'https://... (or upload image on website)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: usernameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Username (login ID, separate from name)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Full name *',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: tamilCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tamil name (optional)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: mobileCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile number',
                  isDense: true,
                ),
              ),
              if (c.activeRole == UserRole.student) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    isDense: true,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bioCtrl,
                maxLength: 280,
                decoration: const InputDecoration(
                  labelText: 'Bio / about',
                  isDense: true,
                ),
              ),
              const Divider(height: 20),
              const Text('Change password (optional)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(
                controller: currPwCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password / DOB (DDMMYYYY)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: newPwCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password (min 6 chars)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final name = nameCtrl.text.trim();
                        if (name.isEmpty) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(content: Text('Full name is required.')),
                          );
                          return;
                        }
                        setSheet(() => saving = true);
                        final err = await c.updateMyProfile(
                          username: usernameCtrl.text.trim(),
                          fullName: name,
                          tamilName: tamilCtrl.text.trim(),
                          mobileNumber: mobileCtrl.text.trim(),
                          email: c.activeRole == UserRole.student ? emailCtrl.text.trim() : null,
                          address: addressCtrl.text.trim(),
                          bio: bioCtrl.text.trim(),
                          profileImage: imgCtrl.text.trim().isNotEmpty ? imgCtrl.text.trim() : null,
                          currentPassword: currPwCtrl.text.trim(),
                          newPassword: newPwCtrl.text.trim(),
                        );
                        if (!ctx.mounted) return;
                        setSheet(() => saving = false);
                        if (err != null) {
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(err)));
                          return;
                        }
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Profile updated successfully.')),
                        );
                      },
                child: Text(saving ? 'Saving…' : 'Save profile'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

