import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/core/utils/form_validators.dart';
import 'package:workshop2/features/director/admin/admin_widgets.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/providers/admin_provider.dart';

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});
  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  @override
  void initState() {
    super.initState();
    final admin = context.read<AdminProvider>();
    Future.microtask(admin.loadAccounts);
  }

  Future<void> _add() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const _AccountDialog(),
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
      title: 'Comptes',
      loading: admin.loading,
      error: admin.error,
      empty: 'Aucun compte trouvé.',
      addLabel: 'Compte',
      itemCount: admin.accounts.length,
      onAdd: _add,
      itemBuilder: (context, index) {
        final account = admin.accounts[index];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              child: Icon(
                account.role == 'teacher'
                    ? Icons.co_present_outlined
                    : Icons.school_outlined,
              ),
            ),
            title: Text(account.fullName),
            subtitle: Text(
              '${account.roleLabel} · ${account.email}${account.isActive ? '' : ' · Désactivé'}',
            ),
            trailing: Switch(
              value: account.isActive,
              onChanged: (value) async {
                final provider = context.read<AdminProvider>();
                final ok = await provider.setAccountActive(
                  id: account.id,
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
}

class _AccountDialog extends StatefulWidget {
  const _AccountDialog();
  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  @override
  void initState() {
    super.initState();
    // Une erreur d'une opération précédente ne doit pas s'afficher ici.
    context.read<AdminProvider>().clearError();
  }

  final _key = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _number = TextEditingController();
  String _role = 'student';
  String? _groupId;
  String _year = Dates.academicYear();
  bool _saving = false;
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _saving = true);
    final admin = context.read<AdminProvider>();
    final ok = await admin.createAccount(
      NewAccount(
        fullName: _name.text,
        email: _email.text,
        password: _password.text,
        role: _role,
        studentNumber: _role == 'student' ? _number.text : null,
        employeeNumber: _role == 'teacher' ? _number.text : null,
        groupId: _role == 'student' ? _groupId : null,
        academicYear: _role == 'student' && _groupId != null ? _year : null,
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
    final admin = context.watch<AdminProvider>();
    final groups = admin.groups;
    return AlertDialog(
      title: const Text('Créer un compte'),
      content: Form(
        key: _key,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Rôle'),
                items: const [
                  DropdownMenuItem(value: 'student', child: Text('Étudiant')),
                  DropdownMenuItem(value: 'teacher', child: Text('Enseignant')),
                ],
                onChanged: (v) => setState(() {
                  _role = v ?? 'student';
                  _groupId = null;
                }),
              ),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nom complet'),
                validator: (v) => requiredText(v, label: 'le nom', max: 120),
              ),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: emailText,
              ),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Mot de passe initial',
                ),
                validator: passwordText,
              ),
              TextFormField(
                controller: _number,
                decoration: InputDecoration(
                  labelText: _role == 'student'
                      ? 'Numéro étudiant (facultatif)'
                      : 'Matricule (facultatif)',
                ),
              ),
              if (_role == 'student' && groups.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: _groupId,
                  decoration: const InputDecoration(
                    labelText: 'Groupe initial (facultatif)',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Aucun'),
                    ),
                    ...groups.map(
                      (StudentGroup g) => DropdownMenuItem<String?>(
                        value: g.id,
                        child: Text(g.label),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _groupId = v),
                ),
                if (_groupId != null)
                  TextFormField(
                    initialValue: _year,
                    decoration: const InputDecoration(
                      labelText: 'Année scolaire',
                    ),
                    onChanged: (v) => _year = v,
                  ),
              ],
              if (admin.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    admin.error!,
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
          child: const Text('Créer'),
        ),
      ],
    );
  }
}
