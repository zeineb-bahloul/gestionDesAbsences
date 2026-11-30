import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/core/utils/form_validators.dart';
import 'package:workshop2/features/director/admin/admin_widgets.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/providers/admin_provider.dart';

class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key});

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  @override
  void initState() {
    super.initState();
    final admin = context.read<AdminProvider>();
    Future.microtask(admin.loadClasses);
  }

  Future<void> _edit({SchoolClass? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _ClassDialog(existing: existing),
    );
    if (!mounted || saved != true) return;
    final admin = context.read<AdminProvider>();
    showAdminResult(context, admin.error == null, admin.error);
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    return AdminPage(
      title: 'Classes',
      loading: admin.loading,
      error: admin.error,
      empty: 'Aucune classe pour le moment. Ajoutez la première classe.',
      addLabel: 'Classe',
      itemCount: admin.classes.length,
      onAdd: () => _edit(),
      itemBuilder: (context, index) {
        final schoolClass = admin.classes[index];
        return Card(
          child: ListTile(
            title: Text(schoolClass.name),
            subtitle: Text(
              '${schoolClass.level} · ${schoolClass.academicYear}',
            ),
            onTap: () => _edit(existing: schoolClass),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: schoolClass.isActive,
                  onChanged: (value) async {
                    final provider = context.read<AdminProvider>();
                    final ok = await provider.setActive('classes', schoolClass.id, value);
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
                      'Supprimer la classe ${schoolClass.name} ?',
                    );
                    if (!confirmed || !context.mounted) return;
                    final ok = await context.read<AdminProvider>().deleteClass(
                      schoolClass.id,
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

class _ClassDialog extends StatefulWidget {
  const _ClassDialog({this.existing});

  final SchoolClass? existing;

  @override
  State<_ClassDialog> createState() => _ClassDialogState();
}

class _ClassDialogState extends State<_ClassDialog> {
  @override
  void initState() {
    super.initState();
    // Une erreur d'une opération précédente ne doit pas s'afficher ici.
    context.read<AdminProvider>().clearError();
  }

  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _level = TextEditingController(text: widget.existing?.level ?? '');
  late final _year = TextEditingController(
    text: widget.existing?.academicYear ?? Dates.academicYear(),
  );
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _level.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final admin = context.read<AdminProvider>();
    final existing = widget.existing;
    final ok = existing == null
        ? await admin.createClass(
            name: _name.text,
            level: _level.text,
            academicYear: _year.text,
          )
        : await admin.updateClass(
            SchoolClass(
              id: existing.id,
              name: _name.text.trim(),
              level: _level.text.trim(),
              academicYear: _year.text.trim(),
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
        widget.existing == null ? 'Nouvelle classe' : 'Modifier la classe',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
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
                controller: _level,
                decoration: const InputDecoration(labelText: 'Niveau'),
                validator: (value) =>
                    requiredText(value, label: 'le niveau', max: 40),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _year,
                decoration: const InputDecoration(labelText: 'Année scolaire'),
                validator: (value) =>
                    requiredText(value, label: 'l\'année', min: 4, max: 20),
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
