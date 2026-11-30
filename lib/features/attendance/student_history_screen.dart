import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/services/sync_service.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/features/complaints/complaint_dialog.dart';
import 'package:workshop2/models/attendance.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/attendance_provider.dart';
import 'package:workshop2/providers/complaint_provider.dart';
import 'package:workshop2/widgets/common.dart';

/// Historique de l'étudiant : statut de chaque séance passée, séances encore
/// en attente en tête.
class StudentHistoryScreen extends StatefulWidget {
  const StudentHistoryScreen({super.key});

  @override
  State<StudentHistoryScreen> createState() => _StudentHistoryScreenState();
}

class _StudentHistoryScreenState extends State<StudentHistoryScreen> {
  AttendanceStatus? _filter;
  bool _pendingOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final complaints = context.read<ComplaintProvider>();
    await context.read<AttendanceProvider>().loadHistory();
    await complaints.load();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceProvider>();
    final sync = context.watch<SyncService>();

    // Une ligne par séance passée ; les présences sans séance chargée
    // (période plus ancienne) restent visibles.
    final rows = <_HistoryRow>[];
    final seen = <String>{};
    for (final session in provider.pastSessions) {
      if (session.cancelled) continue;
      rows.add(_HistoryRow(session: session, record: provider.recordFor(session.id)));
      seen.add(session.id);
    }
    for (final record in provider.mine) {
      if (!seen.contains(record.sessionId)) {
        rows.add(_HistoryRow(record: record));
      }
    }
    rows.sort((a, b) => b.date.compareTo(a.date));

    bool isPending(_HistoryRow row) =>
        row.record == null ||
        row.record!.status == AttendanceStatus.pendingValidation ||
        row.record!.status == AttendanceStatus.contested ||
        (row.session != null && sync.pendingDeclaration(row.session!.id) != null);

    final visible = rows.where((row) {
      if (_pendingOnly) return isPending(row);
      if (_filter != null) return row.record?.status == _filter;
      return true;
    }).toList();
    final pendingCount = rows.where(isPending).length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const PageTitle(
            'Mes présences',
            subtitle: 'Statut officiel de chaque séance. Touchez une absence pour la contester.',
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Toutes'),
                  selected: _filter == null && !_pendingOnly,
                  onSelected: (_) => setState(() {
                    _filter = null;
                    _pendingOnly = false;
                  }),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text('En attente ($pendingCount)'),
                  selected: _pendingOnly,
                  onSelected: (_) => setState(() {
                    _pendingOnly = true;
                    _filter = null;
                  }),
                ),
                for (final status in [
                  AttendanceStatus.present,
                  AttendanceStatus.lateArrival,
                  AttendanceStatus.absent,
                  AttendanceStatus.justified,
                  AttendanceStatus.unjustified,
                ]) ...[
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(status.label),
                    selected: _filter == status,
                    onSelected: (_) => setState(() {
                      _filter = status;
                      _pendingOnly = false;
                    }),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (provider.loadingMine) const LinearProgressIndicator(),
          CacheNotice(visible: provider.mineFromCache, savedAt: provider.mineSavedAt),
          ErrorText(provider.mineError, onRetry: _load),
          if (!provider.loadingMine && visible.isEmpty)
            const EmptyState(message: 'Aucune séance pour ce filtre.'),
          for (final row in visible) _HistoryTile(row: row),
        ],
      ),
    );
  }
}

class _HistoryRow {
  _HistoryRow({this.session, this.record});

  final SessionItem? session;
  final AttendanceRecord? record;

  DateTime get date => session?.startsAt ?? record!.sessionDate;
  String get sessionId => session?.id ?? record!.sessionId;
  String get subject => session?.subjectName ?? record?.subjectName ?? 'Séance';
  String get color => session?.subjectColor ?? record?.subjectColor ?? '#1F4B99';
  String get time =>
      session?.timeRange ?? '${record!.startTime} – ${record!.endTime}';
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.row});

  final _HistoryRow row;

  @override
  Widget build(BuildContext context) {
    final record = row.record;
    final sync = context.watch<SyncService>();
    final complaint = record == null
        ? null
        : context.watch<ComplaintProvider>().forAttendance(record.id);
    final queued = sync.pendingDeclaration(row.sessionId);
    final label = '${row.subject} · ${Dates.date(row.date)} · ${row.time}';

    final extra = [
      if (queued != null)
        queued.status == 'conflict' ? 'Conflit de synchro' : 'Déclaration en attente d\'envoi',
      if (record?.status == AttendanceStatus.pendingValidation)
        'Déclaré ${record!.declaredLabel}, attend l\'enseignant',
      if (complaint != null) 'Réclamation : ${complaint.status.label}',
      if (record?.comment != null) '« ${record!.comment} »',
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          radius: 6,
          backgroundColor: colorFromHex(row.color),
        ),
        title: Text(row.subject),
        subtitle: Text(
          [
            '${Dates.shortDay(row.date)} · ${row.time}',
            ...extra,
          ].join('\n'),
        ),
        isThreeLine: extra.isNotEmpty,
        trailing: StatusChip(record?.status, dense: true),
        onTap: () {
          final current = record;
          if (current != null &&
              current.status == AttendanceStatus.absent &&
              complaint == null &&
              sync.pendingComplaint(current.id) == null) {
            showComplaintDialog(
              context,
              attendanceId: current.id,
              sessionLabel: label,
            );
          } else {
            context.push('${UserRole.student.prefix}/seance/${row.sessionId}');
          }
        },
      ),
    );
  }
}
