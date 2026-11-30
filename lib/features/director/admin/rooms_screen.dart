import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/form_validators.dart';
import 'package:workshop2/features/director/admin/admin_widgets.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/providers/admin_provider.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});
  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  @override
  void initState() {
    super.initState();
    final admin = context.read<AdminProvider>();
    Future.microtask(admin.loadRooms);
  }

  Future<void> _add({RoomItem? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _RoomDialog(existing: existing),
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
      title: 'Salles',
      loading: admin.loading,
      error: admin.error,
      empty: 'Aucune salle enregistrée.',
      addLabel: 'Salle',
      itemCount: admin.rooms.length,
      onAdd: _add,
      itemBuilder: (context, index) {
        final room = admin.rooms[index];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.meeting_room_outlined),
            title: Text(room.name),
            subtitle: Text(
              '${room.capacity} places${room.building == null ? '' : ' · ${room.building}'}',
            ),
            onTap: () => _add(existing: room),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: room.isActive,
                  onChanged: (value) async {
                    final provider = context.read<AdminProvider>();
                    final ok = await provider.setActive('rooms', room.id, value);
                    if (context.mounted && !ok) {
                      showAdminResult(context, false, provider.error);
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (!await confirmDelete(
                          context,
                          'Supprimer la salle ${room.name} ?',
                        ) ||
                        !context.mounted) {
                      return;
                    }
                    final provider = context.read<AdminProvider>();
                    final ok = await provider.deleteRoom(room.id);
                    if (context.mounted) {
                      showAdminResult(context, ok, provider.error);
                    }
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

class _RoomDialog extends StatefulWidget {
  const _RoomDialog({this.existing});
  final RoomItem? existing;
  @override
  State<_RoomDialog> createState() => _RoomDialogState();
}

class _RoomDialogState extends State<_RoomDialog> {
  @override
  void initState() {
    super.initState();
    // Une erreur d'une opération précédente ne doit pas s'afficher ici.
    context.read<AdminProvider>().clearError();
  }

  final _key = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _capacity = TextEditingController(
    text: '${widget.existing?.capacity ?? 30}',
  );
  late final _building = TextEditingController(
    text: widget.existing?.building ?? '',
  );
  bool _saving = false;
  @override
  void dispose() {
    _name.dispose();
    _capacity.dispose();
    _building.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _saving = true);
    final admin = context.read<AdminProvider>();
    final existing = widget.existing;
    final ok = existing == null
        ? await admin.createRoom(
            name: _name.text,
            capacity: int.parse(_capacity.text),
            building: _building.text,
          )
        : await admin.updateRoom(
            RoomItem(
              id: existing.id,
              name: _name.text,
              capacity: int.parse(_capacity.text),
              building: _building.text,
            ),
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
    final error = context.watch<AdminProvider>().error;
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Nouvelle salle' : 'Modifier la salle',
      ),
      content: Form(
        key: _key,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: (v) => requiredText(v, label: 'le nom', max: 80),
              ),
              TextFormField(
                controller: _capacity,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Capacité'),
                validator: capacityText,
              ),
              TextFormField(
                controller: _building,
                decoration: const InputDecoration(
                  labelText: 'Bâtiment (facultatif)',
                ),
                validator: (v) =>
                    (v?.length ?? 0) > 80 ? '80 caractères maximum.' : null,
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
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
