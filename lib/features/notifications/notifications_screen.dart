import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/providers/auth_provider.dart';
import 'package:workshop2/providers/notification_provider.dart';
import 'package:workshop2/widgets/common.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final prefix = context.watch<AuthProvider>().profile?.role.prefix ?? '';
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: provider.load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageTitle(
            'Notifications',
            subtitle: provider.unreadCount == 0
                ? 'Tout est lu.'
                : '${provider.unreadCount} non lue(s)',
            trailing: provider.unreadCount == 0
                ? null
                : TextButton(
                    onPressed: provider.markAllRead,
                    child: const Text('Tout marquer comme lu'),
                  ),
          ),
          if (provider.loading) const LinearProgressIndicator(),
          ErrorText(provider.error, onRetry: provider.load),
          if (!provider.loading && provider.items.isEmpty)
            const EmptyState(
              message: 'Aucune notification.',
              icon: Icons.notifications_none,
            ),
          for (final item in provider.items)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: item.unread
                  ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
                  : null,
              child: ListTile(
                leading: Icon(
                  item.icon,
                  color: item.unread ? theme.colorScheme.primary : null,
                ),
                title: Text(
                  item.title,
                  style: TextStyle(
                    fontWeight: item.unread ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                subtitle: Text('${item.body}\n${Dates.dateTime(item.createdAt)}'),
                isThreeLine: true,
                trailing: item.unread
                    ? Icon(Icons.circle, size: 10, color: theme.colorScheme.primary)
                    : null,
                onTap: () {
                  provider.markRead(item);
                  final sessionId = item.sessionId;
                  if (sessionId != null && prefix.isNotEmpty) {
                    context.push('$prefix/seance/$sessionId');
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}
