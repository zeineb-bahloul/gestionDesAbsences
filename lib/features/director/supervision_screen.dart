import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/attendance.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/attendance_provider.dart';
import 'package:workshop2/providers/dashboard_provider.dart';
import 'package:workshop2/repositories/attendance_repository.dart';
import 'package:workshop2/widgets/common.dart';

/// Toutes les présences et absences, filtrées par étudiant, classe,
/// enseignant, matière, statut et période.
class SupervisionScreen extends StatefulWidget {
  const SupervisionScreen({super.key});

  @override
  State<SupervisionScreen> createState() => _SupervisionScreenState();
}

class _SupervisionScreenState extends State<SupervisionScreen> {
  late DateTimeRange _range = DateTimeRange(
    start: Dates.dateOnly(DateTime.now()).subtract(const Duration(days: 30)),
    end: Dates.dateOnly(DateTime.now()),
  );
  String? _studentId;
  String? _classId;
  String? _teacherId;
  String? _subjectId;
  AttendanceStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DirectorToolsProvider>().loadOptions();
      _search();
    });
  }

  Future<void> _search() {
    return context.read<AttendanceProvider>().loadSupervision(
      SupervisionFilter(
        from: _range.start,
        to: _range.end,
        studentId: _studentId,
        classId: _classId,
        teacherId: _teacherId,
        subjectId: _subjectId,
        status: _status,
      ),
    );
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
      initialDateRange: _range,
    );
    if (picked == null) return;
    setState(() => _range = picked);
    await _search();
  }

  void _reset() {
    setState(() {
      _studentId = null;
      _classId = null;
      _teacherId = null;
      _subjectId = null;
      _status = null;
    });
    _search();
  }

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T?>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return SizedBox(
      width: 220,
      child: DropdownButtonFormField<T?>(
        key: ValueKey('$label-$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: [
          DropdownMenuItem<T?>(value: null, child: const Text('Tous')),
          ...items,
        ],
        onChanged: (selected) {
          onChanged(selected);
          _search();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tools = context.watch<DirectorToolsProvider>();
    final provider = context.watch<AttendanceProvider>();
    final rows = provider.supervision;
    final scheme = Theme.of(context).colorScheme;

    final counts = <AttendanceStatus, int>{};
    for (final row in rows) {
      counts[row.status] = (counts[row.status] ?? 0) + 1;
    }

    return RefreshIndicator(
      onRefresh: _search,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageTitle(
            'Supervision',
            subtitle: 'Présences et absences de l\'établissement (500 lignes au plus).',
            trailing: IconButton(
              tooltip: 'Copier en CSV',
              onPressed: rows.isEmpty ? null : () => _copyCsv(context, rows),
              icon: const Icon(Icons.copy_all_outlined),
            ),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _pickRange,
                icon: const Icon(Icons.date_range),
                label: Text(
                  '${Dates.date(_range.start)} → ${Dates.date(_range.end)}',
                ),
              ),
              _dropdown<String>(
                label: 'Classe',
                value: _classId,
                items: [
                  for (final item in tools.classes)
                    DropdownMenuItem(value: item.id, child: Text(item.label)),
                ],
                onChanged: (value) => setState(() => _classId = value),
              ),
              _dropdown<String>(
                label: 'Étudiant',
                value: _studentId,
                items: [
                  for (final item in tools.students)
                    DropdownMenuItem(value: item.id, child: Text(item.fullName)),
                ],
                onChanged: (value) => setState(() => _studentId = value),
              ),
              _dropdown<String>(
                label: 'Enseignant',
                value: _teacherId,
                items: [
                  for (final item in tools.teachers)
                    DropdownMenuItem(value: item.id, child: Text(item.fullName)),
                ],
                onChanged: (value) => setState(() => _teacherId = value),
              ),
              _dropdown<String>(
                label: 'Matière',
                value: _subjectId,
                items: [
                  for (final item in tools.subjects)
                    DropdownMenuItem(value: item.id, child: Text(item.name)),
                ],
                onChanged: (value) => setState(() => _subjectId = value),
              ),
              _dropdown<AttendanceStatus>(
                label: 'Statut',
                value: _status,
                items: [
                  for (final status in AttendanceStatus.values)
                    DropdownMenuItem(value: status, child: Text(status.label)),
                ],
                onChanged: (value) => setState(() => _status = value),
              ),
              TextButton(onPressed: _reset, child: const Text('Réinitialiser')),
            ],
          ),
          const SizedBox(height: 16),
          if (provider.loadingSupervision) const LinearProgressIndicator(),
          ErrorText(provider.supervisionError, onRetry: _search),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LabelChip('${rows.length} ligne(s)', color: scheme.primary),
              for (final entry in counts.entries)
                LabelChip(
                  '${entry.key.label} : ${entry.value}',
                  color: entry.key.color(scheme),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (!provider.loadingSupervision && rows.isEmpty)
            const EmptyState(message: 'Aucune présence pour ces filtres.'),
          for (final row in rows)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(row.studentName ?? 'Étudiant'),
                subtitle: Text(
                  [
                    '${row.subjectName ?? 'Matière'} · ${Dates.date(row.sessionDate)} ${row.startTime}',
                    [
                      if (row.className != null) row.className!,
                      if (row.groupName != null) row.groupName!,
                      if (row.teacherName != null) row.teacherName!,
                    ].join(' · '),
                  ].join('\n'),
                ),
                isThreeLine: true,
                trailing: StatusChip(row.status, dense: true),
                onTap: () => context.push(
                  '${UserRole.director.prefix}/seance/${row.sessionId}',
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _copyCsv(BuildContext context, List<AttendanceRecord> rows) {
    String cell(Object? value) {
      final text = '${value ?? ''}'.replaceAll('"', '""');
      return '"$text"';
    }

    final buffer = StringBuffer(
      'date;heure;matiere;classe;groupe;etudiant;numero;enseignant;statut;declare;commentaire\n',
    );
    for (final row in rows) {
      buffer.writeln(
        [
          Dates.sql(row.sessionDate),
          row.startTime,
          row.subjectName,
          row.className,
          row.groupName,
          row.studentName,
          row.studentNumber,
          row.teacherName,
          row.status.label,
          row.declaredStatus,
          row.comment,
        ].map(cell).join(';'),
      );
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    showMessage(context, '${rows.length} ligne(s) copiée(s) au format CSV.');
  }
}
