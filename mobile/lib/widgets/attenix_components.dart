import 'package:material_ui/material_ui.dart';
import '../models/attenix_models.dart';
import '../theme/attenix_theme.dart';

class DayOrderBadge extends StatelessWidget {
  final int dayOrder;
  final bool provisional;
  final bool compact;

  const DayOrderBadge({
    super.key,
    required this.dayOrder,
    this.provisional = false,
    this.compact = false,
  });

  static const _roman = {1: 'I', 2: 'II', 3: 'III', 4: 'IV', 5: 'V', 6: 'VI'};

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = provisional
        ? Colors.transparent
        : (isDark ? AttenixColors.indigoBright.withValues(alpha: 0.25) : AttenixColors.ink);
    final fg = provisional
        ? (isDark ? AttenixColors.mint : AttenixColors.ink)
        : Colors.white;
    final border = provisional
        ? (isDark ? AttenixColors.mint : AttenixColors.ink)
        : Colors.transparent;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: compact ? 4 : 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border, width: provisional ? 1.2 : 0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.calendar_today_rounded, size: compact ? 12 : 14, color: isDark ? AttenixColors.mint : (provisional ? AttenixColors.ink : AttenixColors.mint)),
          const SizedBox(width: 6),
          Text(
            'Day Order ${_roman[dayOrder] ?? '$dayOrder'}${provisional ? ' (Provisional)' : ''}',
            style: TextStyle(
              color: fg,
              fontSize: compact ? 11.5 : 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              fontFeatures: AttenixTheme.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive five-step period strip (I–V) pinned across Today.
class PeriodStrip extends StatelessWidget {
  final List<SessionModel> sessions;
  final int selectedPeriod;
  final ValueChanged<int> onSelect;

  const PeriodStrip({
    super.key,
    required this.sessions,
    required this.selectedPeriod,
    required this.onSelect,
  });

  static const _roman = {1: 'I', 2: 'II', 3: 'III', 4: 'IV', 5: 'V'};

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: List.generate(5, (idx) {
        final period = idx + 1;
        final matches = sessions.where((e) => e.period == period);
        final session = matches.isEmpty ? null : matches.first;
        final isSelected = period == selectedPeriod;
        final submitted = session != null &&
            (session.submissionState == SubmissionState.submitted ||
                session.submissionState == SubmissionState.locked);
        final queued = session != null && session.submissionState == SubmissionState.queuedOffline;
        final needsAttention = session != null && session.isMandatory && !submitted && !queued;

        final bg = isSelected
            ? AttenixColors.mint
            : (isDark ? AttenixColors.darkSurface : AttenixColors.surface);
        final fg = isSelected
            ? AttenixColors.ink
            : (isDark ? AttenixColors.darkText : AttenixColors.ink);
        final borderColor = isSelected
            ? AttenixColors.ink.withValues(alpha: 0.15)
            : (needsAttention
                ? AttenixColors.absent.withValues(alpha: 0.65)
                : (isDark ? AttenixColors.darkBorder : AttenixColors.border));

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: idx < 4 ? 8 : 0),
            child: Material(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelect(period),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 58,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor, width: isSelected ? 1.5 : 1),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: AttenixColors.ink.withValues(alpha: 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'P${_roman[period]}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: fg,
                          fontFeatures: AttenixTheme.tabular,
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (submitted)
                        Icon(Icons.check_circle_rounded, size: 13, color: isSelected ? AttenixColors.ink : AttenixColors.present)
                      else if (queued)
                        Icon(Icons.cloud_upload_outlined, size: 13, color: isSelected ? AttenixColors.ink : AttenixColors.late)
                      else if (needsAttention)
                        Icon(Icons.priority_high_rounded, size: 13, color: isSelected ? AttenixColors.ink : AttenixColors.absent)
                      else if (session != null)
                        Text(
                          session.startTime.split(' ').first,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? AttenixColors.ink.withValues(alpha: 0.8) : (isDark ? AttenixColors.darkMutedText : AttenixColors.mutedInk),
                            fontFeatures: AttenixTheme.tabular,
                          ),
                        )
                      else
                        Text(
                          '—',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? AttenixColors.ink.withValues(alpha: 0.65) : (isDark ? AttenixColors.darkMutedText : AttenixColors.mutedInk),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color? backgroundColor;
  final bool outlined;

  const StatusChip({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    this.backgroundColor,
    this.outlined = false,
  });

  factory StatusChip.forSubmission(SubmissionState state) {
    switch (state) {
      case SubmissionState.submitted:
        return const StatusChip(
          label: 'Submitted',
          icon: Icons.check_circle_rounded,
          color: AttenixColors.present,
          backgroundColor: AttenixColors.presentBg,
        );
      case SubmissionState.locked:
        return const StatusChip(
          label: 'Locked',
          icon: Icons.lock_outline_rounded,
          color: AttenixColors.ink,
          backgroundColor: AttenixColors.unmarkedBg,
        );
      case SubmissionState.queuedOffline:
        return const StatusChip(
          label: 'Waiting to sync',
          icon: Icons.cloud_upload_outlined,
          color: AttenixColors.late,
          outlined: true,
        );
      case SubmissionState.draft:
        return const StatusChip(
          label: 'Saved draft',
          icon: Icons.edit_note_rounded,
          color: AttenixColors.od,
          outlined: true,
        );
      case SubmissionState.conflicted:
        return const StatusChip(
          label: 'Conflict review',
          icon: Icons.warning_amber_rounded,
          color: AttenixColors.absent,
          backgroundColor: AttenixColors.absentBg,
        );
      case SubmissionState.rejected:
        return const StatusChip(
          label: 'Rejected',
          icon: Icons.cancel_outlined,
          color: AttenixColors.absent,
          backgroundColor: AttenixColors.absentBg,
        );
      case SubmissionState.syncing:
        return const StatusChip(
          label: 'Synchronising',
          icon: Icons.sync_rounded,
          color: AttenixColors.od,
          backgroundColor: AttenixColors.odBg,
        );
      case SubmissionState.notStarted:
        return const StatusChip(
          label: 'Pending',
          icon: Icons.schedule_rounded,
          color: AttenixColors.unmarked,
          outlined: true,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = outlined
        ? Colors.transparent
        : (isDark ? color.withValues(alpha: 0.2) : (backgroundColor ?? color.withValues(alpha: 0.12)));
    final fg = isDark && color == AttenixColors.ink ? AttenixColors.darkText : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: outlined ? fg : Colors.transparent, width: outlined ? 1.1 : 0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }
}

class OfflineBanner extends StatelessWidget {
  final bool isOffline;
  final int queuedCount;
  final String lastSync;
  final VoidCallback? onSync;

  const OfflineBanner({
    super.key,
    required this.isOffline,
    required this.queuedCount,
    required this.lastSync,
    this.onSync,
  });

  @override
  Widget build(BuildContext context) {
    if (!isOffline && queuedCount == 0) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isOffline ? AttenixColors.lateBg : AttenixColors.odBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isOffline ? AttenixColors.late.withValues(alpha: 0.45) : AttenixColors.od.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            isOffline ? Icons.cloud_off_rounded : Icons.cloud_upload_outlined,
            size: 18,
            color: isOffline ? AttenixColors.late : AttenixColors.od,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isOffline
                      ? 'Offline mode · Last sync $lastSync'
                      : 'Saved on device · $queuedCount waiting to sync',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isOffline ? AttenixColors.late : AttenixColors.od,
                  ),
                ),
                if (queuedCount > 0)
                  const Text(
                    'Queued copies are sealed immediately; reconnect will not reopen edit window.',
                    style: TextStyle(fontSize: 11.5, color: AttenixColors.mutedInk),
                  ),
              ],
            ),
          ),
          if (!isOffline && queuedCount > 0 && onSync != null)
            TextButton(
              onPressed: onSync,
              child: const Text('Sync now', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

/// Prominent gradient hero card reserved strictly for the current session panel.
class HeroSessionCard extends StatelessWidget {
  final SessionModel session;
  final String actionLabel;
  final VoidCallback onAction;

  const HeroSessionCard({
    super.key,
    required this.session,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AttenixColors.mint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Period ${const {1: 'I', 2: 'II', 3: 'III', 4: 'IV', 5: 'V'}[session.period]} · ${session.timeRange}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AttenixColors.ink,
                    fontFeatures: AttenixTheme.tabular,
                  ),
                ),
              ),
              const Spacer(),
              if (session.isCombined)
                _PillTag(label: 'Combined', color: Colors.white.withValues(alpha: 0.16)),
              if (session.isSubstitute)
                _PillTag(label: 'Substitute', color: AttenixColors.mint.withValues(alpha: 0.25)),
              if (session.isMandatory)
                _PillTag(label: 'Mandatory', color: AttenixColors.absent.withValues(alpha: 0.8)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            session.classTitle,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            session.subject,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _MetaItem(icon: Icons.meeting_room_outlined, text: session.room),
              _MetaItem(icon: Icons.groups_outlined, text: '${session.totalCount} students'),
              _MetaItem(icon: Icons.person_outline, text: session.facultyName),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: AttenixColors.mint,
                foregroundColor: AttenixColors.ink,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.fact_check_outlined, size: 20),
              label: Text(actionLabel, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillTag extends StatelessWidget {
  final String label;
  final Color color;
  const _PillTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
    );
  }
}

class _MetaItem extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MetaItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AttenixColors.mint),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.9),
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
