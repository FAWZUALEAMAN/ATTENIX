import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/attenix_repository.dart';
import '../models/attenix_models.dart';
import '../theme/attenix_theme.dart';
import '../widgets/attenix_components.dart';

class TakeAttendanceScreen extends StatefulWidget {
  final AttenixController controller;
  final SessionModel session;
  const TakeAttendanceScreen({
    super.key,
    required this.controller,
    required this.session,
  });

  @override
  State<TakeAttendanceScreen> createState() => _TakeAttendanceScreenState();
}

class _TakeAttendanceScreenState extends State<TakeAttendanceScreen> {
  String _selectedSection = 'ALL'; // 'ALL', 'A', 'B', or 'UNMARKED'
  String _query = '';
  bool _filterUnmarkedOnly = false;
  bool _showDetailsPanel = false;
  Timer? _countdownTimer;
  List<AttendanceMark>? _undoSnapshot;
  List<int>? _undoIndices;

  @override
  void initState() {
    super.initState();
    _startTimerIfNeeded();
  }

  void _startTimerIfNeeded() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final s = widget.session;
      if (s.submissionState == SubmissionState.submitted) {
        final rem = s.remainingEditSeconds(DateTime.now().toUtc());
        if (rem <= 0) {
          s.submissionState = SubmissionState.locked;
        }
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  List<StudentRosterItem> get _visibleRows {
    return widget.session.roster.where((st) {
      if (_selectedSection != 'ALL' && st.section != _selectedSection) return false;
      if (_filterUnmarkedOnly && st.mark != AttendanceMark.unmarked) return false;
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        return st.name.toLowerCase().contains(q) ||
            st.regNo.toLowerCase().contains(q) ||
            st.tamilName.contains(q);
      }
      return true;
    }).toList();
  }

  bool get _isLockedForEdit {
    final st = widget.session.submissionState;
    if (st == SubmissionState.locked || st == SubmissionState.queuedOffline) return true;
    if (st == SubmissionState.submitted) {
      return widget.session.remainingEditSeconds(DateTime.now().toUtc()) <= 0;
    }
    return false;
  }

  void _setMark(StudentRosterItem item, AttendanceMark mark, {String? arrival}) {
    if (_isLockedForEdit) return;
    HapticFeedback.selectionClick();
    setState(() {
      item.mark = mark;
      item.arrivalTime = arrival;
      widget.controller.saveDraft(widget.session);
    });
  }

  void _markAllPresentScoped() {
    if (_isLockedForEdit) return;
    final targets = _visibleRows.where((r) => r.mark == AttendanceMark.unmarked).toList();
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No unmarked students in current view.')),
      );
      return;
    }
    _undoIndices = targets.map((t) => widget.session.roster.indexOf(t)).toList();
    _undoSnapshot = targets.map((t) => t.mark).toList();
    setState(() {
      for (final t in targets) {
        t.mark = AttendanceMark.present;
      }
      widget.controller.saveDraft(widget.session);
    });
    final scope = _selectedSection == 'ALL' ? 'all sections' : 'Section $_selectedSection';
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Marked ${targets.length} unmarked students present ($scope). Exceptions preserved.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (_undoIndices == null || _undoSnapshot == null) return;
            setState(() {
              for (int i = 0; i < _undoIndices!.length; i++) {
                widget.session.roster[_undoIndices![i]].mark = _undoSnapshot![i];
              }
            });
          },
        ),
      ),
    );
  }

  Future<void> _pickLateArrival(StudentRosterItem item) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 34),
      helpText: 'Actual arrival time (9:30 AM+ is late)',
    );
    if (picked == null || !mounted) return;
    final formatted = picked.format(context);
    _setMark(item, AttendanceMark.late, arrival: formatted);
  }

  void _openReviewSheet() {
    final s = widget.session;
    if (s.unmarkedCount > 0) {
      setState(() => _filterUnmarkedOnly = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AttenixColors.absent,
          content: Text('${s.unmarkedCount} students are still unmarked. Filtered to unresolved rows.'),
        ),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Review & submit', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text('${s.classTitle} · ${s.subject} · Period ${s.period}', style: Theme.of(ctx).textTheme.bodyMedium),
            const SizedBox(height: 16),
            _SummaryGrid(session: s),
            const SizedBox(height: 12),
            if (widget.controller.isOffline)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AttenixColors.lateBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AttenixColors.late.withValues(alpha: 0.4)),
                ),
                child: const Text(
                  'Offline submit seals a local copy immediately and queues it for sync. Reconnecting will not start a new 5-minute editing window.',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AttenixColors.late),
                ),
              )
            else
              const Text(
                'After server acceptance, original submitter has 05:00 to edit before the register locks.',
                style: TextStyle(fontSize: 12.5, color: AttenixColors.mutedInk),
              ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                widget.controller.submitSession(s);
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      widget.controller.isOffline
                          ? 'Saved on device · Waiting to sync.'
                          : 'Submitted to server · 5-minute edit window started.',
                    ),
                  ),
                );
              },
              icon: Icon(widget.controller.isOffline ? Icons.cloud_upload_outlined : Icons.check_circle_outline),
              label: Text(widget.controller.isOffline ? 'Seal & queue offline' : 'Confirm submission'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimer(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final sec = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final rows = _visibleRows;
    final remainingUnmarkedInView = rows.where((r) => r.mark == AttendanceMark.unmarked).length;
    final remSeconds = s.remainingEditSeconds(DateTime.now().toUtc());
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.classTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Text('${s.subject} · Period ${s.period} · ${s.room}', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StatusChip.forSubmission(s.submissionState),
          ),
        ],
      ),
      body: Column(
        children: [
          if (s.submissionState == SubmissionState.submitted && remSeconds > 0)
            Container(
              width: double.infinity,
              color: AttenixColors.presentBg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.timer_outlined, size: 17, color: AttenixColors.present),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Submitted · Edit window remaining: ${_formatTimer(remSeconds)} (editing never resets timer)',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AttenixColors.present,
                        fontFeatures: AttenixTheme.tabular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_isLockedForEdit)
            Container(
              width: double.infinity,
              color: isDark ? AttenixColors.darkSurfaceElevated : AttenixColors.unmarkedBg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 17, color: AttenixColors.ink),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.submissionState == SubmissionState.queuedOffline
                          ? 'Saved on device · Waiting to sync (${s.operationId}). Local copy is sealed.'
                          : 'Edit window expired (05:00). Register is locked.',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (s.submissionState == SubmissionState.locked)
                    TextButton(
                      onPressed: () {
                        widget.controller.submitStudentRequest(
                          type: 'Attendance Correction',
                          date: widget.controller.todayDateLabel,
                          periodLabel: 'Period ${s.period} · ${s.subject}',
                          reason: 'Post-lock correction proposed from register view.',
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Correction request sent to DC for verification.')),
                        );
                      },
                      child: const Text('Request correction'),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Column(
              children: [
                if (s.sections.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        _SectionTab(
                          label: 'All ${s.totalCount}',
                          selected: _selectedSection == 'ALL',
                          onTap: () => setState(() => _selectedSection = 'ALL'),
                        ),
                        const SizedBox(width: 8),
                        ...s.sections.map((sec) {
                          final cnt = s.roster.where((r) => r.section == sec).length;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _SectionTab(
                              label: '$sec $cnt',
                              selected: _selectedSection == sec,
                              onTap: () => setState(() => _selectedSection = sec),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'Search name or reg no...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          isDense: true,
                          suffixIcon: _filterUnmarkedOnly
                              ? IconButton(
                                  tooltip: 'Clear unmarked filter',
                                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                                  onPressed: () => setState(() => _filterUnmarkedOnly = false),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _showDetailsPanel = !_showDetailsPanel),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      icon: Icon(_showDetailsPanel ? Icons.expand_less : Icons.tune_rounded, size: 18),
                      label: const Text('Details'),
                    ),
                  ],
                ),
                if (_showDetailsPanel) _SessionDetailsEditor(session: s, controller: widget.controller),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLockedForEdit ? null : _markAllPresentScoped,
                        icon: const Icon(Icons.done_all_rounded, size: 18),
                        label: Text(
                          'Mark all present ($remainingUnmarkedInView)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (!s.isMandatory && !_isLockedForEdit) ...[
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          widget.controller.submitSession(s, detailsOnly: true);
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Session details saved (marking optional for Periods II–V).')),
                          );
                        },
                        child: const Text('Details only'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: rows.isEmpty
                ? const Center(child: Text('No matching students in this filter.'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final st = rows[idx];
                      return _RosterRowCard(
                        student: st,
                        showTamil: widget.controller.s.isTamil,
                        locked: _isLockedForEdit,
                        onPresent: () => _setMark(st, AttendanceMark.present),
                        onAbsent: () => _setMark(st, AttendanceMark.absent),
                        onLate: () => _pickLateArrival(st),
                        onOd: () => _setMark(st, AttendanceMark.od),
                      );
                    },
                  ),
          ),
          // Sticky counts footer
          Container(
            decoration: BoxDecoration(
              color: isDark ? AttenixColors.darkSurface : AttenixColors.surface,
              border: Border(top: BorderSide(color: isDark ? AttenixColors.darkBorder : AttenixColors.border)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _CountPill(label: 'P', count: s.presentCount, color: AttenixColors.present),
                      const SizedBox(width: 6),
                      _CountPill(label: 'A', count: s.absentCount, color: AttenixColors.absent),
                      const SizedBox(width: 6),
                      _CountPill(label: 'L', count: s.lateCount, color: AttenixColors.late),
                      const SizedBox(width: 6),
                      _CountPill(label: 'OD', count: s.odCount, color: AttenixColors.od),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() => _filterUnmarkedOnly = !_filterUnmarkedOnly),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: _filterUnmarkedOnly ? AttenixColors.ink : AttenixColors.unmarkedBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Left: ${s.unmarkedCount}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: _filterUnmarkedOnly ? Colors.white : AttenixColors.ink,
                              fontFeatures: AttenixTheme.tabular,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLockedForEdit ? null : _openReviewSheet,
                      child: Text(
                        s.submissionState == SubmissionState.submitted
                            ? 'Review & save edit'
                            : 'Review & submit',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SectionTab({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? AttenixColors.ink : null, fontFeatures: AttenixTheme.tabular)),
      selected: selected,
      selectedColor: AttenixColors.mint,
      onSelected: (_) => onTap(),
    );
  }
}

class _RosterRowCard extends StatelessWidget {
  final StudentRosterItem student;
  final bool showTamil;
  final bool locked;
  final VoidCallback onPresent;
  final VoidCallback onAbsent;
  final VoidCallback onLate;
  final VoidCallback onOd;

  const _RosterRowCard({
    required this.student,
    required this.showTamil,
    required this.locked,
    required this.onPresent,
    required this.onAbsent,
    required this.onLate,
    required this.onOd,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AttenixColors.darkSurface : AttenixColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: student.mark == AttendanceMark.unmarked
              ? (isDark ? AttenixColors.darkBorder : AttenixColors.border)
              : (student.mark == AttendanceMark.absent
                  ? AttenixColors.absent.withValues(alpha: 0.45)
                  : (student.mark == AttendanceMark.late
                      ? AttenixColors.late.withValues(alpha: 0.5)
                      : AttenixColors.present.withValues(alpha: 0.45))),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showTamil ? student.tamilName : student.name,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${student.regNo} · Sec ${student.section}${student.arrivalTime != null ? ' · ${student.arrivalTime}' : ''}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(fontFeatures: AttenixTheme.tabular),
                ),
              ],
            ),
          ),
          _TapMarkBtn(
            label: 'P',
            active: student.mark == AttendanceMark.present,
            activeColor: AttenixColors.present,
            onTap: locked ? null : onPresent,
          ),
          const SizedBox(width: 6),
          _TapMarkBtn(
            label: 'A',
            active: student.mark == AttendanceMark.absent,
            activeColor: AttenixColors.absent,
            onTap: locked ? null : onAbsent,
          ),
          const SizedBox(width: 2),
          PopupMenuButton<String>(
            enabled: !locked,
            tooltip: 'More statuses (Late / OD)',
            icon: Icon(
              student.mark == AttendanceMark.late
                  ? Icons.schedule_rounded
                  : (student.mark == AttendanceMark.od ? Icons.work_outline_rounded : Icons.more_vert_rounded),
              color: student.mark == AttendanceMark.late
                  ? AttenixColors.late
                  : (student.mark == AttendanceMark.od ? AttenixColors.od : null),
            ),
            onSelected: (v) {
              if (v == 'L') onLate();
              if (v == 'OD') onOd();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'L', child: Text('Late (set arrival time · 9:30 AM+)')),
              PopupMenuItem(value: 'OD', child: Text('On-Duty (OD)')),
            ],
          ),
        ],
      ),
    );
  }
}

class _TapMarkBtn extends StatelessWidget {
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback? onTap;

  const _TapMarkBtn({
    required this.label,
    required this.active,
    required this.activeColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? activeColor : activeColor.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : activeColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _CountPill({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label $count',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
          fontFeatures: AttenixTheme.tabular,
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  final SessionModel session;
  const _SummaryGrid({required this.session});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total roster', style: Theme.of(context).textTheme.bodyMedium),
                Text('${session.totalCount}', style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: AttenixTheme.tabular)),
              ],
            ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Present / Absent / Late / OD'),
                Text(
                  '${session.presentCount}P · ${session.absentCount}A · ${session.lateCount}L · ${session.odCount}OD',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: AttenixTheme.tabular),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Physically present (Late once)'),
                Text(
                  '${session.physicalPresentCount}',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: AttenixColors.present, fontFeatures: AttenixTheme.tabular),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionDetailsEditor extends StatefulWidget {
  final SessionModel session;
  final AttenixController controller;
  const _SessionDetailsEditor({required this.session, required this.controller});

  @override
  State<_SessionDetailsEditor> createState() => _SessionDetailsEditorState();
}

class _SessionDetailsEditorState extends State<_SessionDetailsEditor> {
  late TextEditingController _topicCtrl;
  late TextEditingController _reasonCtrl;

  @override
  void initState() {
    super.initState();
    _topicCtrl = TextEditingController(text: widget.session.topic);
    _reasonCtrl = TextEditingController(text: widget.session.changeReason);
  }

  @override
  void dispose() {
    _topicCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Scheduled (read-only): ${s.subject} · ${s.facultyName}', style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: s.activityType,
              decoration: const InputDecoration(labelText: 'Actual subject / activity', isDense: true),
              items: const [
                DropdownMenuItem(value: 'Same as scheduled', child: Text('Same as scheduled')),
                DropdownMenuItem(value: 'Placement', child: Text('N/A · Placement training')),
                DropdownMenuItem(value: 'Soft skills', child: Text('N/A · Soft skills')),
                DropdownMenuItem(value: 'Seminar', child: Text('N/A · Seminar / guest trainer')),
              ],
              onChanged: (v) => setState(() => s.activityType = v ?? 'Same as scheduled'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _topicCtrl,
              decoration: const InputDecoration(labelText: 'Topic taught / remarks', isDense: true),
              onChanged: (v) => s.topic = v,
            ),
            if (s.activityType != 'Same as scheduled') ...[
              const SizedBox(height: 8),
              TextField(
                controller: _reasonCtrl,
                decoration: const InputDecoration(labelText: 'Reason for change (required)', isDense: true),
                onChanged: (v) => s.changeReason = v,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
