import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/form_validators.dart';
import 'package:workshop2/features/director/admin/admin_widgets.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/providers/admin_provider.dart';

const subjectColors = [
  '#1F4B99',
  '#0F766E',
  '#B45309',
  '#9F1239',
  '#6D28D9',
  '#0369A1',
];

class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  @override
  void initState() {
    super.initState();
    final admin = context.read<AdminProvider>();
    Future.microtask(admin.loadSubjects);
  }

  Future<void> _add({SubjectItem? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _SubjectDialog(existing: existing),
    );
    if (mounted && saved == true) {
      final admin = context.read<AdminProvider>();
      showAdminResult(context, admin.error == null, admin.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    return AdminPage(
      title: 'Matières',
      loading: admin.loading,
      error: admin.error,
      empty: 'Aucune matière. Ajoutez une matière pour préparer l\'emploi du temps.',
      addLabel: 'Matière',
      itemCount: admin.subjects.length,
      onAdd: _add,
      itemBuilder: (context, index) {
        final subject = admin.subjects[index];
        final color = _parseColor(subject.color);
        return Card(
          child: ListTile(
            leading: CircleAvatar(backgroundColor: color, radius: 12),
            title: Text(subject.name),
            subtitle: Text(subject.code),
            onTap: () => _add(existing: subject),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: subject.isActive,
                  onChanged: (value) async {
                    final provider = context.read<AdminProvider>();
                    final ok = await provider.setActive('subjects', subject.id, value);
                    if (context.mounted && !ok) {
                      showAdminResult(context, false, provider.error);
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final confirmed = await confirmDelete(
                      context,
                      'Supprimer ${subject.name} ?',
                    );
                    if (!confirmed || !context.mounted) return;
                    final ok = await context.read<AdminProvider>().deleteSubject(
                      subject.id,
                    );
                    if (!context.mounted) return;
                    showAdminResult(
                      context,
                      ok,
                      context.read<AdminProvider>().error,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SubjectDialog extends StatefulWidget {
  const _SubjectDialog({this.existing});

  final SubjectItem? existing;

  @override
  State<_SubjectDialog> createState() => _SubjectDialogState();
}

class _SubjectDialogState extends State<_SubjectDialog> {
  @override
  void initState() {
    super.initState();
    // Une erreur d'une opération précédente ne doit pas s'afficher ici.
    context.read<AdminProvider>().clearError();
  }

  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _code = TextEditingController(text: widget.existing?.code ?? '');
  late String _color = widget.existing?.color ?? subjectColors.first;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final admin = context.read<AdminProvider>();
    final existing = widget.existing;
    final ok = existing == null
        ? await admin.createSubject(
            name: _name.text,
            code: _code.text,
            color: _color,
          )
        : await admin.updateSubject(
            SubjectItem(
              id: existing.id,
              name: _name.text,
              code: _code.text,
              color: _color,
            ),
          );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
      return;
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final error = context.watch<AdminProvider>().error;
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Nouvelle matière' : 'Modifier la matière',
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nom'),
              validator: (value) =>
                  requiredText(value, label: 'le nom', max: 80),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _code,
              decoration: const InputDecoration(labelText: 'Code'),
              validator: (value) =>
                  requiredText(value, label: 'le code', max: 20),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _color,
              decoration: const InputDecoration(labelText: 'Couleur'),
              items: [
                for (final color in subjectColors)
                  DropdownMenuItem(value: color, child: Text(color)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _color = value);
              },
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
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

Color _parseColor(String hex) {
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  if (value == null) return const Color(0xFF1F4B99);
  return Color(0xFF000000 | value);
}
