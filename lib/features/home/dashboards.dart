import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/features/timetable/calendar_screen.dart';
import 'package:workshop2/models/attendance.dart';
import 'package:workshop2/models/profile.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/dashboard_provider.dart';
import 'package:workshop2/providers/notification_provider.dart';
import 'package:workshop2/widgets/common.dart';

// ---------------------------------------------------------------------------
// Étudiant (US-19)
// ---------------------------------------------------------------------------
class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key, required this.profile});

  final Profile profile;

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<DashboardProvider>().loadStudent(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final notifications = context.watch<NotificationProvider>();
    final scheme = Theme.of(context).colorScheme;
    final rate = dashboard.rate('rate');
    final prefix = UserRole.student.prefix;
    final group = [
      if (widget.profile.className != null) widget.profile.className!,
      if (widget.profile.groupName != null) widget.profile.groupName!,
    ].join(' · ');

    return RefreshIndicator(
      onRefresh: dashboard.loadStudent,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageTitle(
            'Bonjour, ${widget.profile.fullName}',
            subtitle: group.isEmpty ? 'Espace étudiant' : group,
          ),
          if (dashboard.loading) const LinearProgressIndicator(),
          CacheNotice(visible: dashboard.fromCache, savedAt: dashboard.savedAt),
          ErrorText(dashboard.error, onRetry: dashboard.loadStudent),
          _RateCard(rate: rate),
          const SizedBox(height: 10),
          StatGrid(
            children: [
              StatCard(
                label: 'Séances passées',
                value: '${dashboard.count('sessions')}',
                icon: Icons.event_note,
              ),
              StatCard(
                label: 'Présences',
                value: '${dashboard.count('present')}',
                icon: AttendanceStatus.present.icon,
                color: AttendanceStatus.present.color(scheme),
              ),
              StatCard(
                label: 'Absences',
                value:
                    '${dashboard.count('absent') + dashboard.count('unjustified')}',
                icon: AttendanceStatus.absent.icon,
                color: AttendanceStatus.absent.color(scheme),
                onTap: () => context.go('$prefix/presences'),
              ),
              StatCard(
                label: 'Retards',
                value: '${dashboard.count('late')}',
                icon: AttendanceStatus.lateArrival.icon,
                color: AttendanceStatus.lateArrival.color(scheme),
              ),
              StatCard(
                label: 'Absences justifiées',
                value: '${dashboard.count('justified')}',
                icon: AttendanceStatus.justified.icon,
                color: AttendanceStatus.justified.color(scheme),
              ),
              StatCard(
                label: 'En attente',
                value:
                    '${dashboard.count('pending') + dashboard.count('contested')}',
                icon: AttendanceStatus.pendingValidation.icon,
                color: AttendanceStatus.pendingValidation.color(scheme),
                onTap: () => context.go('$prefix/presences'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Dernières notifications',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () => context.go('$prefix/notifications'),
                child: const Text('Tout voir'),
              ),
            ],
          ),
          if (notifications.items.isEmpty)
            const EmptyState(message: 'Aucune notification.')
          else
            for (final item in notifications.latest())
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(item.icon),
                  title: Text(
                    item.title,
                    style: TextStyle(
                      fontWeight: item.unread ? FontWeight.w700 : null,
                    ),
                  ),
                  subtitle: Text(item.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ),
        ],
      ),
    );
  }
}

class _RateCard extends StatelessWidget {
  const _RateCard({required this.rate});

  final double? rate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = rate;
    final color = value == null
        ? theme.colorScheme.outline
        : value >= 90
        ? Colors.green.shade700
        : value >= 75
        ? Colors.orange.shade700
        : theme.colorScheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              height: 64,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: value == null ? 0 : value / 100,
                    strokeWidth: 7,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.15),
                  ),
                  Center(
                    child: Icon(Icons.trending_up, color: color),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Taux d\'assiduité', style: theme.textTheme.titleMedium),
                  Text(
                    value == null ? '—' : '${value.toStringAsFixed(1)} %',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '(présences + retards) / séances validées',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Enseignant (US-20)
// ---------------------------------------------------------------------------
class TeacherDashboard extends StatefulWidget {
  const TeacherDashboard({super.key, required this.profile});

  final Profile profile;

  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() =>
      context.read<DashboardProvider>().loadTeacher(widget.profile.id);

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final scheme = Theme.of(context).colorScheme;
    final prefix = UserRole.teacher.prefix;
    final today = Dates.day(DateTime.now());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageTitle(
            'Bonjour, ${widget.profile.fullName}',
            subtitle: today[0].toUpperCase() + today.substring(1),
          ),
          if (dashboard.loading) const LinearProgressIndicator(),
          CacheNotice(visible: dashboard.fromCache, savedAt: dashboard.savedAt),
          ErrorText(dashboard.error, onRetry: _load),
          StatGrid(
            children: [
              StatCard(
                label: 'Séances aujourd\'hui',
                value: '${dashboard.count('today_sessions')}',
                icon: Icons.today,
                onTap: () => context.go('$prefix/emploi-du-temps'),
              ),
              StatCard(
                label: 'Étudiants suivis',
                value: '${dashboard.count('students')}',
                icon: Icons.groups_outlined,
              ),
              StatCard(
                label: 'Présents aujourd\'hui',
                value: '${dashboard.count('today_present')}',
                icon: AttendanceStatus.present.icon,
                color: AttendanceStatus.present.color(scheme),
              ),
              StatCard(
                label: 'Absents aujourd\'hui',
                value: '${dashboard.count('today_absent')}',
                icon: AttendanceStatus.absent.icon,
                color: AttendanceStatus.absent.color(scheme),
              ),
              StatCard(
                label: 'Déclarations à valider',
                value: '${dashboard.count('pending_validations')}',
                icon: AttendanceStatus.pendingValidation.icon,
                color: AttendanceStatus.pendingValidation.color(scheme),
              ),
              StatCard(
                label: 'Réclamations en attente',
                value: '${dashboard.count('pending_complaints')}',
                icon: Icons.report_outlined,
                color: Colors.purple.shade400,
                onTap: () => context.go('$prefix/reclamations'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Séances du jour',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (dashboard.todaySessions.isEmpty)
            const EmptyState(
              message: 'Aucune séance aujourd\'hui.',
              icon: Icons.event_available_outlined,
            )
          else
            for (final session in dashboard.todaySessions)
              SessionTile(session: session, role: UserRole.teacher),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Directeur (US-21)
// ---------------------------------------------------------------------------
class DirectorDashboard extends StatefulWidget {
  const DirectorDashboard({super.key, required this.profile});

  final Profile profile;

  @override
  State<DirectorDashboard> createState() => _DirectorDashboardState();
}

class _DirectorDashboardState extends State<DirectorDashboard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<DashboardProvider>().loadDirector(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final byStatus = <AttendanceStatus, int>{};
    final rawStatus = dashboard.data['by_status'];
    if (rawStatus is Map) {
      rawStatus.forEach((key, value) {
        final status = AttendanceStatus.tryParse(key);
        if (status != null && value is num) byStatus[status] = value.toInt();
      });
    }
    final total = byStatus.values.fold<int>(0, (sum, value) => sum + value);
    final present = (byStatus[AttendanceStatus.present] ?? 0) +
        (byStatus[AttendanceStatus.lateArrival] ?? 0);
    final absent = (byStatus[AttendanceStatus.absent] ?? 0) +
        (byStatus[AttendanceStatus.unjustified] ?? 0) +
        (byStatus[AttendanceStatus.justified] ?? 0) +
        (byStatus[AttendanceStatus.contested] ?? 0);
    final validated = present + absent;
    final rate = validated == 0 ? null : 100 * present / validated;

    final bySubject = <Map<String, dynamic>>[
      if (dashboard.data['by_subject'] is List)
        for (final item in dashboard.data['by_subject'] as List)
          if (item is Map<String, dynamic>) item,
    ];

    return RefreshIndicator(
      onRefresh: () => dashboard.loadDirector(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageTitle(
            'Tableau de bord',
            subtitle: 'Établissement · ${dashboard.periodDays} derniers jours',
            trailing: PopupMenuButton<int>(
              tooltip: 'Période',
              initialValue: dashboard.periodDays,
              onSelected: (days) => dashboard.loadDirector(days: days),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 7, child: Text('7 jours')),
                PopupMenuItem(value: 30, child: Text('30 jours')),
                PopupMenuItem(value: 90, child: Text('90 jours')),
                PopupMenuItem(value: 365, child: Text('12 mois')),
              ],
              icon: const Icon(Icons.date_range),
            ),
          ),
          if (dashboard.loading) const LinearProgressIndicator(),
          ErrorText(dashboard.error, onRetry: () => dashboard.loadDirector()),
          StatGrid(
            children: [
              StatCard(
                label: 'Étudiants actifs',
                value: '${dashboard.count('students')}',
                icon: Icons.school_outlined,
              ),
              StatCard(
                label: 'Enseignants actifs',
                value: '${dashboard.count('teachers')}',
                icon: Icons.co_present_outlined,
              ),
              StatCard(
                label: 'Séances',
                value: '${dashboard.count('sessions')}',
                icon: Icons.event_note,
              ),
              StatCard(
                label: 'Présences (dont retards)',
                value: '$present',
                icon: AttendanceStatus.present.icon,
                color: AttendanceStatus.present.color(scheme),
              ),
              StatCard(
                label: 'Absences',
                value: '$absent',
                icon: AttendanceStatus.absent.icon,
                color: AttendanceStatus.absent.color(scheme),
              ),
              StatCard(
                label: 'Taux global',
                value: rate == null ? '—' : '${rate.toStringAsFixed(1)} %',
                icon: Icons.trending_up,
              ),
              StatCard(
                label: 'Litiges ouverts',
                value: '${dashboard.count('open_disputes')}',
                icon: Icons.gavel_outlined,
                color: Colors.purple.shade400,
                onTap: () => context.go('${UserRole.director.prefix}/litiges'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Répartition des statuts', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: total == 0
                  ? const EmptyState(message: 'Aucune présence sur la période.')
                  : Row(
                      children: [
                        SizedBox(
                          width: 160,
                          height: 160,
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 36,
                              sections: [
                                for (final entry in byStatus.entries)
                                  PieChartSectionData(
                                    value: entry.value.toDouble(),
                                    color: entry.key.color(scheme),
                                    radius: 40,
                                    title: '${(100 * entry.value / total).round()}%',
                                    titleStyle: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final entry in byStatus.entries)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 3),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 6,
                                        backgroundColor: entry.key.color(scheme),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(child: Text(entry.key.label)),
                                      Text('${entry.value}'),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Présences et absences par matière', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
              child: bySubject.isEmpty
                  ? const EmptyState(message: 'Aucune donnée sur la période.')
                  : SizedBox(
                      height: 220,
                      child: _SubjectChart(rows: bySubject),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            children: [
              LabelChip('Présences', color: Colors.green.shade700),
              LabelChip('Absences', color: scheme.error),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubjectChart extends StatelessWidget {
  const _SubjectChart({required this.rows});

  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    var maxY = 1.0;
    for (final row in rows) {
      final present = (row['present'] as num?)?.toDouble() ?? 0;
      final absent = (row['absent'] as num?)?.toDouble() ?? 0;
      if (present > maxY) maxY = present;
      if (absent > maxY) maxY = absent;
    }

    return BarChart(
      BarChartData(
        maxY: maxY * 1.15,
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 32),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= rows.length) {
                  return const SizedBox.shrink();
                }
                final name = rows[index]['subject'] as String? ?? '';
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    name.length > 10 ? '${name.substring(0, 9)}…' : name,
                    style: const TextStyle(fontSize: 11),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var index = 0; index < rows.length; index++)
            BarChartGroupData(
              x: index,
              barsSpace: 4,
              barRods: [
                BarChartRodData(
                  toY: (rows[index]['present'] as num?)?.toDouble() ?? 0,
                  color: Colors.green.shade700,
                  width: 12,
                ),
                BarChartRodData(
                  toY: (rows[index]['absent'] as num?)?.toDouble() ?? 0,
                  color: scheme.error,
                  width: 12,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
