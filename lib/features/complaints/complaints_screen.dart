import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/features/complaints/complaint_dialog.dart';
import 'package:workshop2/models/complaint.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/auth_provider.dart';
import 'package:workshop2/providers/complaint_provider.dart';
import 'package:workshop2/widgets/common.dart';

/// Une seule liste, trois usages :
/// - étudiant : suivi de ses réclamations et réponses ;
/// - enseignant : accepter, refuser ou transmettre ;
/// - directeur : trancher les litiges transmis.
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key});

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  bool _openOnly = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<ComplaintProvider>().load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ComplaintProvider>();
    final role = context.watch<AuthProvider>().profile?.role ?? UserRole.student;

    final Set<ComplaintStatus> openStatuses = switch (role) {
      UserRole.director => {ComplaintStatus.escalated},
      UserRole.teacher => {ComplaintStatus.submitted},
      UserRole.student => {ComplaintStatus.submitted, ComplaintStatus.escalated},
    };
    final items = _openOnly
        ? provider.withStatus(openStatuses)
        : (role == UserRole.director
              ? provider.withStatus({
                  ComplaintStatus.escalated,
                  ComplaintStatus.directorAccepted,
                  ComplaintStatus.directorRejected,
                })
              : provider.complaints);

    final title = switch (role) {
      UserRole.director => 'Litiges',
      UserRole.teacher => 'Réclamations à traiter',
      UserRole.student => 'Mes réclamations',
    };
    final subtitle = switch (role) {
      UserRole.director =>
        'Réclamations transmises par les enseignants. Votre décision fixe le statut de l\'absence.',
      UserRole.teacher =>
        'Absences contestées sur vos séances. Le motif de votre réponse est obligatoire.',
      UserRole.student =>
        'Pour contester une absence, ouvrez-la depuis l\'historique des présences.',
    };

    return RefreshIndicator(
      onRefresh: provider.load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageTitle(title, subtitle: subtitle),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(role == UserRole.student ? 'En cours' : 'À traiter'),
                selected: _openOnly,
                onSelected: (_) => setState(() => _openOnly = true),
              ),
              ChoiceChip(
                label: const Text('Toutes'),
                selected: !_openOnly,
                onSelected: (_) => setState(() => _openOnly = false),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (provider.loading) const LinearProgressIndicator(),
          CacheNotice(visible: provider.fromCache),
          ErrorText(provider.error, onRetry: provider.load),
          if (!provider.loading && items.isEmpty)
            EmptyState(
              message: _openOnly
                  ? 'Rien à traiter pour le moment.'
                  : 'Aucune réclamation.',
              icon: Icons.task_alt,
            ),
          for (final complaint in items)
            ComplaintCard(complaint: complaint, role: role),
        ],
      ),
    );
  }
}

class ComplaintCard extends StatelessWidget {
  const ComplaintCard({super.key, required this.complaint, required this.role});

  final Complaint complaint;
  final UserRole role;

  Future<void> _review(BuildContext context, String decision) async {
    final title = switch (decision) {
      'accept' => 'Accepter la réclamation',
      'reject' => 'Refuser la réclamation',
      _ => 'Transmettre au directeur',
    };
    final response = await askText(
      context,
      title: title,
      label: 'Motif (obligatoire)',
      confirm: 'Confirmer',
      minLength: 5,
    );
    if (response == null || !context.mounted) return;
    final result = await context.read<ComplaintProvider>().review(
      complaintId: complaint.id,
      decision: decision,
      response: response,
    );
    if (context.mounted) showMessage(context, result.message);
  }

  Future<void> _decide(BuildContext context, bool accept) async {
    final motive = await askText(
      context,
      title: accept ? 'Justifier l\'absence' : 'Maintenir l\'absence injustifiée',
      label: 'Motif de la décision (obligatoire)',
      confirm: 'Trancher',
      minLength: 5,
    );
    if (motive == null || !context.mounted) return;
    final result = await context.read<ComplaintProvider>().decide(
      complaintId: complaint.id,
      accept: accept,
      motive: motive,
    );
    if (context.mounted) showMessage(context, result.message);
  }

  Future<void> _attach(BuildContext context) async {
    final picked = await pickJustification(context);
    if (picked == null || !context.mounted) return;
    final result = await context.read<ComplaintProvider>().attach(
      complaintId: complaint.id,
      bytes: picked.bytes,
      fileName: picked.name,
    );
    if (context.mounted) showMessage(context, result.message);
  }

  Future<void> _open(BuildContext context, ComplaintAttachment file) async {
    final url = await context.read<ComplaintProvider>().attachmentUrl(
      file.storagePath,
    );
    if (url == null) {
      if (context.mounted) showMessage(context, 'Justificatif inaccessible.');
      return;
    }
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      showMessage(context, 'Impossible d\'ouvrir le justificatif.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = context.watch<ComplaintProvider>().isBusy(complaint.id);
    final status = complaint.status;
    final canReview = role == UserRole.teacher &&
        status == ComplaintStatus.submitted;
    final canDecide = role == UserRole.director &&
        status == ComplaintStatus.escalated;
    final canAttach = role == UserRole.student && status.open;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    complaint.sessionLabel,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                LabelChip(status.label, color: status.color(theme.colorScheme)),
              ],
            ),
            if (role != UserRole.student && complaint.studentName != null) ...[
              const SizedBox(height: 4),
              Text(
                complaint.studentName!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              'Déposée le ${Dates.dateTime(complaint.createdAt)}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Text('Motif : ${complaint.reason}'),
            if (complaint.teacherResponse != null) ...[
              const SizedBox(height: 8),
              Text('Réponse de l\'enseignant : ${complaint.teacherResponse}'),
            ],
            if (complaint.directorDecision != null) ...[
              const SizedBox(height: 8),
              Text('Décision du directeur : ${complaint.directorDecision}'),
            ],
            if (complaint.attachments.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final file in complaint.attachments)
                    ActionChip(
                      avatar: const Icon(Icons.description_outlined, size: 18),
                      label: Text(file.fileName),
                      onPressed: () => _open(context, file),
                    ),
                ],
              ),
            ],
            if (busy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ] else if (canReview || canDecide || canAttach) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canReview) ...[
                    FilledButton(
                      onPressed: () => _review(context, 'accept'),
                      child: const Text('Accepter'),
                    ),
                    OutlinedButton(
                      onPressed: () => _review(context, 'reject'),
                      child: const Text('Refuser'),
                    ),
                    TextButton(
                      onPressed: () => _review(context, 'escalate'),
                      child: const Text('Transmettre au directeur'),
                    ),
                  ],
                  if (canDecide) ...[
                    FilledButton(
                      onPressed: () => _decide(context, true),
                      child: const Text('Justifier'),
                    ),
                    OutlinedButton(
                      onPressed: () => _decide(context, false),
                      child: const Text('Rejeter'),
                    ),
                  ],
                  if (canAttach)
                    TextButton.icon(
                      onPressed: () => _attach(context),
                      icon: const Icon(Icons.attach_file),
                      label: const Text('Ajouter un justificatif'),
                    ),
                ],
              ),
            ],
            if (complaint.sessionId != null && role != UserRole.director)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.push(
                    '${role.prefix}/seance/${complaint.sessionId}',
                  ),
                  child: const Text('Voir la séance'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
