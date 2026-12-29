import 'package:material_ui/material_ui.dart';
import '../data/attenix_repository.dart';
import '../theme/attenix_theme.dart';

class NotificationsSheet extends StatefulWidget {
  final AttenixController controller;
  const NotificationsSheet({super.key, required this.controller});

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) {
    final items = widget.controller.notifications
        .where((n) => !_unreadOnly || n.unread)
        .toList();
    final today = items.where((n) => n.isToday).toList();
    final earlier = items.where((n) => !n.isToday).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      builder: (ctx, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Row(
              children: [
                Text(widget.controller.s.notifications, style: Theme.of(ctx).textTheme.titleLarge),
                const Spacer(),
                FilterChip(
                  label: const Text('Unread only'),
                  selected: _unreadOnly,
                  selectedColor: AttenixColors.mint,
                  onSelected: (v) => setState(() => _unreadOnly = v),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(16),
              children: [
                if (today.isNotEmpty) ...[
                  Text('Today', style: Theme.of(ctx).textTheme.labelLarge),
                  const SizedBox(height: 8),
                  ...today.map((n) => _NotifCard(
                        title: n.title,
                        body: n.body,
                        time: n.timeLabel,
                        tag: n.tag,
                        unread: n.unread,
                        onTap: () {
                          widget.controller.markNotificationRead(n.id);
                          setState(() {});
                        },
                      )),
                  const SizedBox(height: 16),
                ],
                if (earlier.isNotEmpty) ...[
                  Text('Earlier', style: Theme.of(ctx).textTheme.labelLarge),
                  const SizedBox(height: 8),
                  ...earlier.map((n) => _NotifCard(
                        title: n.title,
                        body: n.body,
                        time: n.timeLabel,
                        tag: n.tag,
                        unread: n.unread,
                        onTap: () {
                          widget.controller.markNotificationRead(n.id);
                          setState(() {});
                        },
                      )),
                ],
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: Text('No notifications in this filter.')),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotifCard extends StatelessWidget {
  final String title;
  final String body;
  final String time;
  final String tag;
  final bool unread;
  final VoidCallback onTap;

  const _NotifCard({
    required this.title,
    required this.body,
    required this.time,
    required this.tag,
    required this.unread,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: unread ? AttenixColors.indigo : AttenixColors.unmarkedBg,
          child: Icon(
            unread ? Icons.notifications_active_outlined : Icons.notifications_none_rounded,
            color: unread ? Colors.white : AttenixColors.mutedInk,
            size: 18,
          ),
        ),
        title: Text(title, style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w600, fontSize: 14.5)),
        subtitle: Text('$body\n$tag · $time', style: const TextStyle(fontSize: 12.5)),
        isThreeLine: true,
      ),
    );
  }
}
