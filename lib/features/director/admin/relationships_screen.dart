import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/features/director/admin/admin_widgets.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/providers/admin_provider.dart';

class RelationshipsScreen extends StatefulWidget {
  const RelationshipsScreen({super.key, required this.enrollments});
  final bool enrollments;
  @override
  State<RelationshipsScreen> createState() => _RelationshipsScreenState();
}

class _RelationshipsScreenState extends State<RelationshipsScreen> {
  @override
  void initState() {
    super.initState();
    final admin = context.read<AdminProvider>();
    Future.microtask(() {
      if (widget.enrollments) {
        admin.loadEnrollments();
      } else {
        admin.loadAssignments();
      }
    });
  }

  Future<void> _add() async {
    final provider = context.read<AdminProvider>();
    final ready = widget.enrollments
        ? provider.accounts.any((a) => a.role == 'student') &&
              provider.groups.isNotEmpty
        : provider.accounts.any((a) => a.role == 'teacher') &&
              provider.subjects.isNotEmpty &&
              provider.groups.isNotEmpty;
    if (!ready) {
      showAdminResult(
        context,
        false,
        widget.enrollments
            ? 'Créez d’abord un étudiant et un groupe.'
            : 'Créez d’abord un enseignant, une matière et un groupe.',
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _RelationDialog(enrollments: widget.enrollments),
    );
    if (ok == true && mounted) showAdminResult(context, true, null);
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    if (widget.enrollments) {
      return AdminPage(
        title: 'Inscriptions',
        loading: admin.loading,
        error: admin.error,
        empty: 'Aucune inscription enregistrée.',
        addLabel: 'Inscription',
        itemCount: admin.enrollments.length,
        onAdd: _add,
        itemBuilder: (context, index) {
          final row = admin.enrollments[index];
          return Card(
            child: ListTile(
              leading: const Icon(Icons.school_outlined),
              title: Text(row.studentName),
              subtitle: Text(
                '${row.groupLabel} · ${row.academicYear} · ${row.isActive ? 'Active' : 'Inactive'}',
              ),
              trailing: Switch(
                value: row.isActive,
                onChanged: (value) async {
                  final provider = context.read<AdminProvider>();
                  final ok = await provider.setEnrollmentActive(
                    id: row.id,
                    isActive: value,
                  );
                  if (context.mounted && !ok) {
                    showAdminResult(context, false, provider.error);
                  }
                },
              ),
            ),
          );
        },
      );
    }
    return AdminPage(
      title: 'Affectations enseignants',
      loading: admin.loading,
      error: admin.error,
      empty: 'Aucune affectation enregistrée.',
      addLabel: 'Affectation',
      itemCount: admin.assignments.length,
      onAdd: _add,
      itemBuilder: (context, index) {
        final row = admin.assignments[index];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.assignment_ind_outlined),
            title: Text(row.teacherName),
            subtitle: Text('${row.subjectName} · ${row.groupLabel}'),
            trailing: IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirmDelete(
                      context,
                      'Supprimer cette affectation ?',
                    ) ||
                    !context.mounted) {
                  return;
                }
                final provider = context.read<AdminProvider>();
                final ok = await provider.deleteAssignment(row.id);
                if (context.mounted) {
                  showAdminResult(context, ok, provider.error);
                }
              },
            ),
          ),
        );
      },
    );
  }
}

class _RelationDialog extends StatefulWidget {
  const _RelationDialog({required this.enrollments});
  final bool enrollments;
  @override
  State<_RelationDialog> createState() => _RelationDialogState();
}

class _RelationDialogState extends State<_RelationDialog> {
  @override
  void initState() {
    super.initState();
    // Une erreur d'une opération précédente ne doit pas s'afficher ici.
    context.read<AdminProvider>().clearError();
  }

  String? _personId;
  String? _groupId;
  String? _subjectId;
  String _year = Dates.academicYear();
  bool _saving = false;
  String? _missing;

  Future<void> _save() async {
    if (_personId == null ||
        _groupId == null ||
        (!widget.enrollments && _subjectId == null)) {
      setState(() => _missing = 'Remplissez tous les champs.');
      return;
    }
    _missing = null;
    setState(() => _saving = true);
    final admin = context.read<AdminProvider>();
    final ok = widget.enrollments
        ? await admin.createEnrollment(
            studentId: _personId!,
            groupId: _groupId!,
            academicYear: _year,
          )
        : await admin.createAssignment(
            teacherId: _personId!,
            groupId: _groupId!,
            subjectId: _subjectId!,
          );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final people = admin.accounts
        .where((a) => a.role == (widget.enrollments ? 'student' : 'teacher'))
        .toList();
    return AlertDialog(
      title: Text(
        widget.enrollments ? 'Nouvelle inscription' : 'Nouvelle affectation',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: widget.enrollments ? 'Étudiant' : 'Enseignant',
              ),
              initialValue: _personId,
              items: [
                for (final AccountRecord p in people)
                  DropdownMenuItem(value: p.id, child: Text(p.fullName)),
              ],
              onChanged: (v) => setState(() => _personId = v),
            ),
            if (!widget.enrollments)
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Matière'),
                initialValue: _subjectId,
                items: [
                  for (final SubjectItem s in admin.subjects)
                    DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) => setState(() => _subjectId = v),
              ),
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(labelText: 'Groupe'),
              initialValue: _groupId,
              items: [
                for (final StudentGroup g in admin.groups)
                  DropdownMenuItem(value: g.id, child: Text(g.label)),
              ],
              onChanged: (v) => setState(() => _groupId = v),
            ),
            if (widget.enrollments)
              TextFormField(
                initialValue: _year,
                decoration: const InputDecoration(labelText: 'Année scolaire'),
                onChanged: (v) => _year = v,
              ),
            if ((_missing ?? admin.error) != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  (_missing ?? admin.error)!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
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
