import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/form_validators.dart';
import 'package:workshop2/features/director/admin/admin_widgets.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/providers/admin_provider.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  @override
  void initState() {
    super.initState();
    final admin = context.read<AdminProvider>();
    Future.microtask(admin.loadGroups);
  }

  Future<void> _add({StudentGroup? existing}) async {
    final classes = context.read<AdminProvider>().classes;
    if (classes.isEmpty) {
      showAdminResult(context, false, 'Créez d\'abord une classe.');
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _GroupDialog(classes: classes, existing: existing),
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
      title: 'Groupes',
      loading: admin.loading,
      error: admin.error,
      empty: 'Aucun groupe. Un groupe appartient à une classe.',
      addLabel: 'Groupe',
      itemCount: admin.groups.length,
      onAdd: _add,
      itemBuilder: (context, index) {
        final group = admin.groups[index];
        return Card(
          child: ListTile(
            title: Text(group.name),
            subtitle: Text(group.label),
            onTap: () => _add(existing: group),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: group.isActive,
                  onChanged: (value) async {
                    final provider = context.read<AdminProvider>();
                    final ok = await provider.setActive('groups', group.id, value);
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
                      'Supprimer le groupe ${group.name} ?',
                    );
                    if (!confirmed || !context.mounted) return;
                    final ok = await context.read<AdminProvider>().deleteGroup(
                      group.id,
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

class _GroupDialog extends StatefulWidget {
  const _GroupDialog({required this.classes, this.existing});

  final List<SchoolClass> classes;
  final StudentGroup? existing;

  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  @override
  void initState() {
    super.initState();
    // Une erreur d'une opération précédente ne doit pas s'afficher ici.
    context.read<AdminProvider>().clearError();
  }

  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late String _classId = widget.existing?.classId ?? widget.classes.first.id;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final admin = context.read<AdminProvider>();
    final ok = widget.existing == null
        ? await admin.createGroup(classId: _classId, name: _name.text)
        : await admin.updateGroup(id: widget.existing!.id, name: _name.text);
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
        widget.existing == null ? 'Nouveau groupe' : 'Modifier le groupe',
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.existing == null)
              DropdownButtonFormField<String>(
                initialValue: _classId,
                decoration: const InputDecoration(labelText: 'Classe'),
                items: [
                  for (final schoolClass in widget.classes)
                    DropdownMenuItem(
                      value: schoolClass.id,
                      child: Text(schoolClass.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _classId = value);
                },
              ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nom du groupe'),
              validator: (value) =>
                  requiredText(value, label: 'le nom', max: 40),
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
