import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/services/local_database.dart';
import 'package:workshop2/core/services/sync_service.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/features/complaints/complaint_dialog.dart';
import 'package:workshop2/models/attendance.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/attendance_provider.dart';
import 'package:workshop2/providers/auth_provider.dart';
import 'package:workshop2/providers/complaint_provider.dart';
import 'package:workshop2/providers/schedule_provider.dart';
import 'package:workshop2/widgets/common.dart';

class SessionDetailScreen extends StatefulWidget {
  const SessionDetailScreen({super.key, required this.sessionId, this.initial});

  final String sessionId;
  final SessionItem? initial;

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  SessionItem? _session;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _session = widget.initial;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final role = context.read<AuthProvider>().profile?.role;
    final schedule = context.read<ScheduleProvider>();
    final attendance = context.read<AttendanceProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fresh = await schedule.findSession(widget.sessionId);
      if (fresh != null) _session = fresh;
      if (_session == null) _error = 'Séance introuvable.';
      if (role == UserRole.student) {
        await attendance.loadMine();
        if (mounted) await context.read<ComplaintProvider>().load();
      } else if (_session != null) {
        await attendance.loadRoster(widget.sessionId);
      }
    } catch (error) {
      _error = 'Impossible de charger la séance.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthProvider>().profile?.role;
    final session = _session;

    if (session == null) {
      return Center(
        child: _loading
            ? const CircularProgressIndicator()
            : EmptyState(message: _error ?? 'Séance introuvable.'),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SessionHeader(session: session),
          const SizedBox(height: 16),
          if (_loading) const LinearProgressIndicator(),
          if (role == UserRole.student)
            _StudentPanel(session: session)
          else if (role != null)
            _RosterPanel(session: session, role: role, onChanged: _load),
        ],
      ),
    );
  }
}

class _SessionHeader extends StatelessWidget {
  const _SessionHeader({required this.session});

  final SessionItem session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = colorFromHex(session.subjectColor);
    final day = Dates.day(session.date);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 8,
                  backgroundColor: session.cancelled ? Colors.grey : color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    session.subjectName,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                if (session.cancelled)
                  LabelChip('Annulée', color: theme.colorScheme.error),
              ],
            ),
            const SizedBox(height: 12),
            _InfoLine(
              Icons.event,
              '${day[0].toUpperCase()}${day.substring(1)} · ${session.timeRange}',
            ),
            if (session.roomName.isNotEmpty)
              _InfoLine(Icons.meeting_room_outlined, session.roomName),
            _InfoLine(Icons.groups_outlined, session.groupLabel),
            if (session.teacherName.isNotEmpty)
              _InfoLine(Icons.co_present_outlined, session.teacherName),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.outline),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Étudiant : déclaration (US-11), suivi, conflit (US-25), réclamation (US-15).
// ---------------------------------------------------------------------------
class _StudentPanel extends StatefulWidget {
  const _StudentPanel({required this.session});

  final SessionItem session;

  @override
  State<_StudentPanel> createState() => _StudentPanelState();
}

class _StudentPanelState extends State<_StudentPanel> {
  bool _sending = false;

  Future<void> _declare(String declared) async {
    setState(() => _sending = true);
    final message = await context.read<AttendanceProvider>().declare(
      widget.session.id,
      declared,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    showMessage(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceProvider>();
    final sync = context.watch<SyncService>();
    final complaints = context.watch<ComplaintProvider>();
    final theme = Theme.of(context);
    final session = widget.session;
    final record = attendance.recordFor(session.id);
    final operation = sync.pendingDeclaration(session.id);
    final complaint = record == null ? null : complaints.forAttendance(record.id);
    final complaintQueued =
        record != null && sync.pendingComplaint(record.id) != null;

    final canDeclare = session.canDeclare &&
        (record == null ||
            record.status == AttendanceStatus.pendingValidation) &&
        operation?.status != 'conflict';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ma présence', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Statut officiel : '),
                    StatusChip(record?.status),
                  ],
                ),
                if (record?.declaredStatus != null) ...[
                  const SizedBox(height: 8),
                  Text('Vous avez déclaré : ${record!.declaredLabel}'),
                ],
                if (record?.status == AttendanceStatus.pendingValidation) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Ce n\'est pas encore une présence validée : l\'enseignant doit confirmer.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                if (record?.comment != null) ...[
                  const SizedBox(height: 8),
                  Text('Commentaire de l\'enseignant : ${record!.comment}'),
                ],
                if (record?.validatedAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Enregistré le ${Dates.dateTime(record!.validatedAt!)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (operation != null) ...[
          const SizedBox(height: 12),
          _OperationCard(operation: operation, record: record),
        ],
        const SizedBox(height: 16),
        if (session.cancelled)
          const Text('Séance annulée : aucune déclaration possible.')
        else if (!session.canDeclare)
          const Text('Vous pourrez vous déclarer le jour de la séance.')
        else if (canDeclare) ...[
          FilledButton.icon(
            onPressed: _sending ? null : () => _declare('present'),
            icon: const Icon(Icons.how_to_reg),
            label: const Text('Je suis présent'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _sending ? null : () => _declare('absent'),
            icon: const Icon(Icons.person_off_outlined),
            label: const Text('Je suis absent'),
          ),
        ],
        if (record?.status == AttendanceStatus.absent &&
            complaint == null &&
            !complaintQueued) ...[
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: () => showComplaintDialog(
              context,
              attendanceId: record!.id,
              sessionLabel:
                  '${session.subjectName} · ${Dates.date(session.date)} · ${session.timeRange}',
            ),
            icon: const Icon(Icons.gavel_outlined),
            label: const Text('Contester cette absence'),
          ),
        ],
        if (complaintQueued) ...[
          const SizedBox(height: 12),
          const Text('Réclamation en attente d\'envoi (hors ligne).'),
        ],
        if (complaint != null) ...[
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.gavel_outlined),
              title: const Text('Réclamation'),
              subtitle: Text(
                [
                  complaint.status.label,
                  if (complaint.teacherResponse != null)
                    'Enseignant : ${complaint.teacherResponse}',
                  if (complaint.directorDecision != null)
                    'Directeur : ${complaint.directorDecision}',
                ].join('\n'),
              ),
              isThreeLine: complaint.teacherResponse != null,
            ),
          ),
        ],
      ],
    );
  }
}

/// Déclaration encore dans la file locale, ou refusée par le serveur.
class _OperationCard extends StatelessWidget {
  const _OperationCard({required this.operation, required this.record});

  final PendingOperation operation;
  final AttendanceRecord? record;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sync = context.read<SyncService>();
    final declared = operation.payload['declared'] == 'present'
        ? 'présent'
        : 'absent';
    final local =
        'Votre déclaration « $declared » du ${Dates.dateTime(operation.createdAt)}';

    if (operation.status == 'pending') {
      return Card(
        color: Colors.orange.withValues(alpha: 0.1),
        child: ListTile(
          leading: const Icon(Icons.cloud_upload_outlined),
          title: const Text('En attente d\'envoi'),
          subtitle: Text(
            '$local partira au retour du réseau. Elle n\'est pas validée.',
          ),
        ),
      );
    }

    final current = record;
    final server = current == null
        ? 'Le serveur a refusé la déclaration.'
        : 'Décision enregistrée : ${current.status.label}'
              '${current.validatedAt == null ? '' : ' le ${Dates.dateTime(current.validatedAt!)}'}.';
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.sync_problem, color: scheme.onErrorContainer),
                const SizedBox(width: 8),
                Text(
                  'Conflit de synchronisation',
                  style: TextStyle(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '$local n\'a pas été appliquée. ${operation.error ?? ''}\n$server\nLa décision de l\'enseignant reste valable.',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => sync.dismiss(operation.id),
                child: const Text('J\'ai compris'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Enseignant : appel, validation, correction (US-12, US-13).
// Directeur : lecture et annulation de la séance.
// ---------------------------------------------------------------------------
class _RosterPanel extends StatelessWidget {
  const _RosterPanel({
    required this.session,
    required this.role,
    required this.onChanged,
  });

  final SessionItem session;
  final UserRole role;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceProvider>();
    final roster = attendance.rosterFor(session.id);
    final theme = Theme.of(context);
    final canEdit = role == UserRole.teacher && !session.cancelled;

    final counts = <AttendanceStatus?, int>{};
    for (final entry in roster) {
      counts[entry.status] = (counts[entry.status] ?? 0) + 1;
    }
    final toValidate = roster
        .where(
          (entry) =>
              entry.status == null ||
              entry.status == AttendanceStatus.pendingValidation,
        )
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Liste d\'appel (${roster.length})',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (canEdit && toValidate > 0)
              FilledButton.tonal(
                onPressed: () async {
                  final done = await attendance.validateAll(session.id);
                  if (context.mounted) {
                    showMessage(context, '$done ligne(s) enregistrée(s).');
                  }
                },
                child: const Text('Tout valider'),
              ),
            if (role == UserRole.director)
              TextButton.icon(
                onPressed: () async {
                  final ok = await context
                      .read<ScheduleProvider>()
                      .setSessionCancelled(session.id, !session.cancelled);
                  if (!context.mounted) return;
                  showMessage(
                    context,
                    ok
                        ? (session.cancelled
                              ? 'Séance rétablie.'
                              : 'Séance annulée.')
                        : 'L\'opération a échoué.',
                  );
                  if (ok) await onChanged();
                },
                icon: Icon(session.cancelled ? Icons.restore : Icons.event_busy),
                label: Text(session.cancelled ? 'Rétablir' : 'Annuler la séance'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final status in [
              AttendanceStatus.present,
              AttendanceStatus.lateArrival,
              AttendanceStatus.absent,
              AttendanceStatus.pendingValidation,
            ])
              if ((counts[status] ?? 0) > 0)
                LabelChip(
                  '${status.label} : ${counts[status]}',
                  color: status.color(theme.colorScheme),
                ),
            if ((counts[null] ?? 0) > 0)
              LabelChip(
                'Non saisis : ${counts[null]}',
                color: theme.colorScheme.outline,
              ),
          ],
        ),
        const SizedBox(height: 8),
        CacheNotice(visible: attendance.rosterFromCache),
        ErrorText(attendance.rosterError),
        if (canEdit)
          Text(
            'Présent, retard ou absent. Une correction garde l\'ancienne valeur dans l\'historique.',
            style: theme.textTheme.bodySmall,
          ),
        const SizedBox(height: 8),
        if (roster.isEmpty && !attendance.loadingRoster)
          const EmptyState(
            message: 'Aucun étudiant inscrit dans ce groupe.',
            icon: Icons.group_off_outlined,
          ),
        for (final entry in roster)
          _RosterTile(session: session, entry: entry, canEdit: canEdit),
      ],
    );
  }
}

class _RosterTile extends StatelessWidget {
  const _RosterTile({
    required this.session,
    required this.entry,
    required this.canEdit,
  });

  final SessionItem session;
  final RosterEntry entry;
  final bool canEdit;

  Future<void> _set(
    BuildContext context,
    AttendanceStatus status, {
    String? comment,
  }) async {
    final ok = await context.read<AttendanceProvider>().setStatus(
      sessionId: session.id,
      studentId: entry.studentId,
      status: status,
      comment: comment ?? entry.comment,
    );
    if (!ok && context.mounted) {
      showMessage(
        context,
        context.read<AttendanceProvider>().rosterError ?? 'Échec de l\'appel.',
      );
    }
  }

  Future<void> _comment(BuildContext context) async {
    final current = entry.status;
    if (current == null || !AttendanceStatus.callStatuses.contains(current)) {
      showMessage(context, 'Posez d\'abord un statut, puis ajoutez le commentaire.');
      return;
    }
    final text = await askText(
      context,
      title: 'Commentaire',
      label: 'Commentaire (visible par l\'étudiant)',
      initial: entry.comment,
    );
    if (text == null || !context.mounted) return;
    await _set(context, current, comment: text);
  }

  @override
  Widget build(BuildContext context) {
    final saving = context.watch<AttendanceProvider>().isSaving(entry.studentId);
    final theme = Theme.of(context);
    final status = entry.status;
    final locked = status != null &&
        !AttendanceStatus.callStatuses.contains(status) &&
        status != AttendanceStatus.pendingValidation;

    final subtitle = [
      if (entry.studentNumber != null) 'N° ${entry.studentNumber}',
      if (entry.source == 'self_declaration' && entry.declaredStatus != null)
        'Déclaré : ${entry.declaredStatus == 'present' ? 'présent' : 'absent'}',
      if (entry.comment != null) '« ${entry.comment} »',
      if (locked) 'Suivi par la réclamation',
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.fullName, style: theme.textTheme.titleSmall),
                      if (subtitle.isNotEmpty)
                        Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (saving)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  StatusChip(status, dense: true),
              ],
            ),
            if (canEdit && !locked) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final option in AttendanceStatus.callStatuses)
                    ChoiceChip(
                      avatar: Icon(option.icon, size: 16),
                      label: Text(option.label),
                      selected: status == option,
                      onSelected: saving || status == option
                          ? null
                          : (_) => _set(context, option),
                    ),
                  IconButton(
                    tooltip: 'Commentaire',
                    onPressed: saving ? null : () => _comment(context),
                    icon: const Icon(Icons.comment_outlined),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
