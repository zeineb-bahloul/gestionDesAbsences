import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/providers/complaint_provider.dart';
import 'package:workshop2/widgets/common.dart';

const _maxFileBytes = 5 * 1024 * 1024;

/// Choisit un justificatif (PDF ou image, 5 Mo au plus).
Future<({Uint8List bytes, String name})?> pickJustification(
  BuildContext context,
) async {
  try {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg'],
      withData: true,
    );
    final file = result?.files.single;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return null;
    if (bytes.length > _maxFileBytes) {
      if (context.mounted) {
        showMessage(context, 'Le fichier dépasse 5 Mo.');
      }
      return null;
    }
    return (bytes: bytes, name: file.name);
  } catch (error) {
    if (context.mounted) {
      showMessage(context, 'Impossible d\'ouvrir le fichier : $error');
    }
    return null;
  }
}

/// Réclamation sur une absence : motif obligatoire, justificatif facultatif.
Future<void> showComplaintDialog(
  BuildContext context, {
  required String attendanceId,
  required String sessionLabel,
}) async {
  final message = await showDialog<String>(
    context: context,
    builder: (_) =>
        _ComplaintDialog(attendanceId: attendanceId, sessionLabel: sessionLabel),
  );
  if (message != null && context.mounted) showMessage(context, message);
}

class _ComplaintDialog extends StatefulWidget {
  const _ComplaintDialog({
    required this.attendanceId,
    required this.sessionLabel,
  });

  final String attendanceId;
  final String sessionLabel;

  @override
  State<_ComplaintDialog> createState() => _ComplaintDialogState();
}

class _ComplaintDialogState extends State<_ComplaintDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  Uint8List? _bytes;
  String? _fileName;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await pickJustification(context);
    if (picked == null || !mounted) return;
    setState(() {
      _bytes = picked.bytes;
      _fileName = picked.name;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await context.read<ComplaintProvider>().submit(
      attendanceId: widget.attendanceId,
      reason: _reason.text.trim(),
      fileBytes: _bytes,
      fileName: _fileName,
    );
    if (!mounted) return;
    if (result.ok) {
      Navigator.pop(context, result.message);
    } else {
      setState(() {
        _saving = false;
        _error = result.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Contester l\'absence'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.sessionLabel),
              const SizedBox(height: 16),
              TextFormField(
                controller: _reason,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Motif',
                  hintText: 'Expliquez pourquoi cette absence doit être justifiée.',
                ),
                validator: (value) => (value?.trim().length ?? 0) < 10
                    ? 'Le motif doit contenir au moins 10 caractères.'
                    : null,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pick,
                icon: const Icon(Icons.attach_file),
                label: Text(_fileName ?? 'Joindre un justificatif (facultatif)'),
              ),
              if (_fileName != null)
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _bytes = null;
                          _fileName = null;
                        }),
                  child: const Text('Retirer le fichier'),
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: scheme.error)),
              ],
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
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Envoyer'),
        ),
      ],
    );
  }
}
