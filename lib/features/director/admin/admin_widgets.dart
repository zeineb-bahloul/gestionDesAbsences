import 'package:flutter/material.dart';

class AdminPage extends StatelessWidget {
  const AdminPage({
    super.key,
    required this.title,
    required this.loading,
    required this.error,
    required this.empty,
    required this.itemCount,
    required this.itemBuilder,
    required this.onAdd,
    this.addLabel = 'Ajouter',
  });

  final String title;
  final bool loading;
  final String? error;
  final String empty;
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final VoidCallback onAdd;
  final String addLabel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : itemCount == 0
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(empty, textAlign: TextAlign.center),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
                    itemCount: itemCount,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: itemBuilder,
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: loading ? null : onAdd,
        icon: const Icon(Icons.add),
        label: Text(addLabel),
      ),
    );
  }
}

Future<bool> confirmDelete(BuildContext context, String message) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

void showAdminResult(BuildContext context, bool ok, String? error) {
  if (!context.mounted) return;
  final message = ok
      ? 'Enregistrement effectué.'
      : (error ?? 'L\'opération a échoué.');
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
