import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/features/director/admin/admin_widgets.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/providers/schedule_provider.dart';
import 'package:workshop2/widgets/common.dart';

/// Créneaux hebdomadaires et génération des séances datées.
class TimetableAdminScreen extends StatefulWidget {
  const TimetableAdminScreen({super.key});

  @override
  State<TimetableAdminScreen> createState() => _TimetableAdminScreenState();
}

class _TimetableAdminScreenState extends State<TimetableAdminScreen> {
  String? _groupFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<ScheduleProvider>().loadSlots(),
    );
  }

  Future<void> _add() async {
    final schedule = context.read<ScheduleProvider>();
    if (schedule.assignments.isEmpty || schedule.rooms.isEmpty) {
      showMessage(
        context,
        'Créez d\'abord une salle et une affectation enseignant / matière / groupe.',
      );
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _SlotDialog(initialGroupId: _groupFilter),
    );
    if (saved == true && mounted) showMessage(context, 'Créneau enregistré.');
  }

  Future<void> _generate() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      initialDateRange: DateTimeRange(
        start: Dates.dateOnly(now),
        end: Dates.dateOnly(now).add(const Duration(days: 27)),
      ),
      helpText: 'Période des séances',
      saveText: 'Générer',
    );
    if (range == null || !mounted) return;
    final schedule = context.read<ScheduleProvider>();
    final count = await schedule.generate(range.start, range.end);
    if (!mounted) return;
    showMessage(
      context,
      count == null
          ? (schedule.slotsError ?? 'La génération a échoué.')
          : count == 0
          ? 'Aucune nouvelle séance : la période est déjà générée.'
          : '$count séance(s) créée(s) du ${Dates.date(range.start)} au ${Dates.date(range.end)}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedule = context.watch<ScheduleProvider>();
    final slots = [
      for (final slot in schedule.slots)
        if (_groupFilter == null || slot.groupId == _groupFilter) slot,
    ];

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          PageTitle(
            'Emploi du temps',
            subtitle:
                'Créneaux hebdomadaires. Un chevauchement de salle, d\'enseignant ou de groupe est refusé.',
            trailing: IconButton.filledTonal(
              tooltip: 'Générer les séances',
              onPressed: _generate,
              icon: const Icon(Icons.auto_awesome_motion_outlined),
            ),
          ),
          DropdownButtonFormField<String?>(
            initialValue: _groupFilter,
            decoration: const InputDecoration(labelText: 'Groupe'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Tous les groupes'),
              ),
              for (final group in schedule.groups)
                DropdownMenuItem<String?>(
                  value: group.id,
                  child: Text(group.label),
                ),
            ],
            onChanged: (value) => setState(() => _groupFilter = value),
          ),
          const SizedBox(height: 12),
          if (schedule.slotsLoading) const LinearProgressIndicator(),
          ErrorText(schedule.slotsError, onRetry: schedule.loadSlots),
          if (!schedule.slotsLoading && slots.isEmpty)
            const EmptyState(
              message: 'Aucun créneau. Ajoutez le premier cours de la semaine.',
              icon: Icons.calendar_view_week,
            ),
          for (var day = 1; day <= 7; day++)
            if (slots.any((slot) => slot.dayOfWeek == day)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 6),
                child: Text(
                  Dates.weekdayLabel(day),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final slot in slots)
                if (slot.dayOfWeek == day) _SlotTile(slot: slot),
            ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: schedule.slotsLoading ? null : _add,
        icon: const Icon(Icons.add),
        label: const Text('Créneau'),
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({required this.slot});

  final TimetableSlot slot;

  @override
  Widget build(BuildContext context) {
    final schedule = context.read<ScheduleProvider>();
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          radius: 8,
          backgroundColor: slot.isActive
              ? colorFromHex(slot.subjectColor)
              : theme.colorScheme.outline,
        ),
        title: Text(
          '${slot.startTime} – ${slot.endTime} · ${slot.subjectName}',
          style: TextStyle(
            decoration: slot.isActive ? null : TextDecoration.lineThrough,
          ),
        ),
        subtitle: Text(
          '${slot.groupLabel} · ${slot.roomName} · ${slot.teacherName} · ${slot.academicYear}',
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (action) async {
            bool ok;
            if (action == 'toggle') {
              ok = await schedule.setSlotActive(slot.id, !slot.isActive);
            } else {
              final confirmed = await confirmDelete(
                context,
                'Supprimer ce créneau ? Impossible s\'il a déjà des séances : désactivez-le plutôt.',
              );
              if (!confirmed) return;
              ok = await schedule.deleteSlot(slot.id);
            }
            if (!context.mounted) return;
            showAdminResult(context, ok, schedule.slotsError);
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'toggle',
              child: Text(slot.isActive ? 'Désactiver' : 'Réactiver'),
            ),
            const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
          ],
        ),
      ),
    );
  }
}

class _SlotDialog extends StatefulWidget {
  const _SlotDialog({this.initialGroupId});

  final String? initialGroupId;

  @override
  State<_SlotDialog> createState() => _SlotDialogState();
}

class _SlotDialogState extends State<_SlotDialog> {
  final _formKey = GlobalKey<FormState>();
  String? _assignmentId;
  String? _roomId;
  int _day = 1;
  TimeOfDay _start = const TimeOfDay(hour: 8, minute: 30);
  TimeOfDay _end = const TimeOfDay(hour: 10, minute: 0);
  late final _year = TextEditingController(text: Dates.academicYear());
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  Future<void> _pickTime(bool start) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_minutes(_end) <= _minutes(_start)) {
      setState(() => _error = 'L\'heure de fin doit être après l\'heure de début.');
      return;
    }
    final schedule = context.read<ScheduleProvider>();
    final assignment = schedule.assignments.firstWhere(
      (item) => item.id == _assignmentId,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await schedule.createSlot(
      teacherId: assignment.teacherId,
      subjectId: assignment.subjectId,
      groupId: assignment.groupId,
      roomId: _roomId!,
      dayOfWeek: _day,
      startTime: Dates.sqlTime(_start),
      endTime: Dates.sqlTime(_end),
      academicYear: _year.text,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = schedule.slotsError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final schedule = context.watch<ScheduleProvider>();
    final assignments = [
      for (final item in schedule.assignments)
        if (widget.initialGroupId == null ||
            item.groupId == widget.initialGroupId)
          item,
    ];

    return AlertDialog(
      title: const Text('Nouveau créneau'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _assignmentId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Cours (enseignant · matière · groupe)',
                ),
                items: [
                  for (final item in assignments)
                    DropdownMenuItem(
                      value: item.id,
                      child: Text(
                        '${item.teacherName} · ${item.subjectName} · ${item.groupLabel}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                validator: (value) =>
                    value == null ? 'Choisissez un cours.' : null,
                onChanged: (value) => setState(() => _assignmentId = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _roomId,
                decoration: const InputDecoration(labelText: 'Salle'),
                items: [
                  for (final room in schedule.rooms)
                    DropdownMenuItem(
                      value: room.id,
                      child: Text('${room.name} (${room.capacity} places)'),
                    ),
                ],
                validator: (value) =>
                    value == null ? 'Choisissez une salle.' : null,
                onChanged: (value) => setState(() => _roomId = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _day,
                decoration: const InputDecoration(labelText: 'Jour'),
                items: [
                  for (var day = 1; day <= 7; day++)
                    DropdownMenuItem(
                      value: day,
                      child: Text(Dates.weekdayLabel(day)),
                    ),
                ],
                onChanged: (value) => setState(() => _day = value ?? 1),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(true),
                      icon: const Icon(Icons.schedule),
                      label: Text('Début ${Dates.sqlTime(_start)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(false),
                      icon: const Icon(Icons.schedule),
                      label: Text('Fin ${Dates.sqlTime(_end)}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _year,
                decoration: const InputDecoration(labelText: 'Année scolaire'),
                validator: (value) => (value?.trim().length ?? 0) < 4
                    ? 'Indiquez l\'année scolaire.'
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
