import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/app_notification.dart';
import 'package:workshop2/providers/dashboard_provider.dart';
import 'package:workshop2/widgets/common.dart';

/// Journal d'audit (US-27) : qui a modifié quoi, quand, ancienne et nouvelle
/// valeur. Écrit par des triggers PostgreSQL, lisible par le directeur seul.
class AuditScreen extends StatefulWidget {
  const AuditScreen({super.key});

  @override
  State<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<AuditScreen> {
  static const _tables = {
    'attendance': 'Présences',
    'complaints': 'Réclamations',
    'timetable': 'Emploi du temps',
    'sessions': 'Séances',
    'profiles': 'Comptes',
    'enrollments': 'Inscriptions',
    'teacher_subjects': 'Affectations',
    'classes': 'Classes',
    'groups': 'Groupes',
    'subjects': 'Matières',
    'rooms': 'Salles',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<DirectorToolsProvider>().loadAudit(table: 'attendance'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tools = context.watch<DirectorToolsProvider>();

    return RefreshIndicator(
      onRefresh: () => tools.loadAudit(table: tools.auditTable),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const PageTitle(
            'Historique des modifications',
            subtitle: '200 dernières opérations. Les autres rôles n\'y ont pas accès.',
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Tout'),
                  selected: tools.auditTable == null,
                  onSelected: (_) => tools.loadAudit(),
                ),
                for (final entry in _tables.entries) ...[
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: tools.auditTable == entry.key,
                    onSelected: (_) => tools.loadAudit(table: entry.key),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (tools.loadingAudit) const LinearProgressIndicator(),
          ErrorText(tools.auditError),
          if (!tools.loadingAudit && tools.audit.isEmpty)
            const EmptyState(message: 'Aucune opération enregistrée.'),
          for (final entry in tools.audit)
            _AuditTile(entry: entry, tableLabel: _tables[entry.tableName]),
        ],
      ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.entry, this.tableLabel});

  final AuditEntry entry;
  final String? tableLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final changes = entry.changes;
    final color = switch (entry.action) {
      'insert' => Colors.green.shade700,
      'delete' => theme.colorScheme.error,
      _ => Colors.orange.shade800,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        shape: const Border(),
        leading: Icon(Icons.history, color: color),
        title: Text('${entry.actionLabel} · ${tableLabel ?? entry.tableName}'),
        subtitle: Text(
          '${entry.actorName ?? 'Système'} · ${Dates.dateTime(entry.createdAt)}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Enregistrement : ${entry.recordId}', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          if (changes.isEmpty)
            const Text('Aucune colonne modifiée.')
          else
            Table(
              columnWidths: const {
                0: IntrinsicColumnWidth(),
                1: FlexColumnWidth(),
                2: FlexColumnWidth(),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.top,
              children: [
                TableRow(
                  children: [
                    _cell(context, 'Colonne', bold: true),
                    _cell(context, 'Avant', bold: true),
                    _cell(context, 'Après', bold: true),
                  ],
                ),
                for (final change in changes.entries)
                  TableRow(
                    children: [
                      _cell(context, change.key),
                      _cell(context, _format(change.value.$1)),
                      _cell(context, _format(change.value.$2)),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static String _format(Object? value) {
    if (value == null) return '—';
    final text = '$value';
    return text.length > 80 ? '${text.substring(0, 79)}…' : text;
  }

  Widget _cell(BuildContext context, String text, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}
