import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/core/services/local_database.dart';
import 'package:workshop2/core/services/sync_service.dart';
import 'package:workshop2/core/utils/dates.dart';

/// Indicateur de synchro (US-26) : à jour, en attente, synchronisation ou
/// conflit. Un tap ouvre le détail de la file.
class SyncIndicator extends StatelessWidget {
  const SyncIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService>();
    final online = context.watch<ConnectivityService>().online;
    final scheme = Theme.of(context).colorScheme;
    final status = sync.status;
    final count = sync.operations.length;

    final (IconData icon, Color color) = switch (status) {
      SyncStatus.upToDate =>
        online
            ? (Icons.cloud_done_outlined, Colors.green.shade600)
            : (Icons.cloud_off_outlined, scheme.outline),
      SyncStatus.pending => (Icons.cloud_upload_outlined, Colors.orange.shade700),
      SyncStatus.syncing => (Icons.sync, scheme.primary),
      SyncStatus.conflict => (Icons.sync_problem, scheme.error),
    };
    final label = online || status != SyncStatus.upToDate
        ? status.label
        : 'Hors ligne';

    return IconButton(
      tooltip: count == 0 ? label : '$label ($count)',
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => const _SyncSheet(),
      ),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: Icon(icon, color: color),
      ),
    );
  }
}

class _SyncSheet extends StatelessWidget {
  const _SyncSheet();

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService>();
    final online = context.watch<ConnectivityService>().online;
    final operations = sync.operations;
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Synchronisation', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              [
                online ? 'Réseau disponible' : 'Hors ligne',
                sync.status.label,
                if (sync.lastSync != null)
                  'dernier envoi ${Dates.dateTime(sync.lastSync!)}',
              ].join(' · '),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            if (operations.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Aucune action en attente.'),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final operation in operations)
                      _OperationTile(operation: operation),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (operations.any((operation) => operation.status == 'pending'))
              FilledButton.icon(
                onPressed: online && !sync.syncing ? sync.flush : null,
                icon: const Icon(Icons.sync),
                label: const Text('Synchroniser maintenant'),
              ),
          ],
        ),
      ),
    );
  }
}

class _OperationTile extends StatelessWidget {
  const _OperationTile({required this.operation});

  final PendingOperation operation;

  @override
  Widget build(BuildContext context) {
    final sync = context.read<SyncService>();
    final scheme = Theme.of(context).colorScheme;
    final title = switch (operation.type) {
      OperationTypes.declareAttendance =>
        'Déclaration « ${operation.payload['declared'] == 'present' ? 'présent' : 'absent'} »',
      OperationTypes.submitComplaint => 'Réclamation',
      _ => operation.type,
    };
    final (String state, Color color) = switch (operation.status) {
      'conflict' => ('Conflit', scheme.error),
      'failed' => ('Refusée', scheme.error),
      _ => ('En attente', Colors.orange.shade700),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(title),
        subtitle: Text(
          [
            'Saisie le ${Dates.dateTime(operation.createdAt)}',
            if (operation.error != null) operation.error!,
          ].join('\n'),
        ),
        isThreeLine: operation.error != null,
        leading: Icon(
          operation.status == 'pending' ? Icons.schedule : Icons.sync_problem,
          color: color,
        ),
        trailing: operation.status == 'pending'
            ? Text(state, style: TextStyle(color: color))
            : Wrap(
                children: [
                  if (operation.status == 'failed')
                    IconButton(
                      tooltip: 'Réessayer',
                      icon: const Icon(Icons.refresh),
                      onPressed: () => sync.retry(operation.id),
                    ),
                  IconButton(
                    tooltip: 'Retirer de la file',
                    icon: const Icon(Icons.close),
                    onPressed: () => sync.dismiss(operation.id),
                  ),
                ],
              ),
      ),
    );
  }
}
