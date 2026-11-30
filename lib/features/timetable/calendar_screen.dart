import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/attendance_provider.dart';
import 'package:workshop2/providers/auth_provider.dart';
import 'package:workshop2/providers/schedule_provider.dart';
import 'package:workshop2/widgets/common.dart';

/// Calendrier des séances selon le rôle : l'étudiant voit son groupe,
/// l'enseignant ses séances, le directeur tout l'établissement.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const _viewKey = 'calendar_week_view';

  DateTime _focused = Dates.dateOnly(DateTime.now());
  DateTime _selected = Dates.dateOnly(DateTime.now());
  bool _weekView = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load(_focused);
      final profile = context.read<AuthProvider>().profile;
      if (profile?.role == UserRole.student) {
        context.read<AttendanceProvider>().loadMine();
      }
    });
    _restoreView();
  }

  Future<void> _restoreView() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_viewKey);
      if (saved != null && mounted) setState(() => _weekView = saved);
    } catch (error) {
      debugPrint('Préférence de vue : $error');
    }
  }

  Future<void> _saveView(bool weekView) async {
    setState(() => _weekView = weekView);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_viewKey, weekView);
    } catch (error) {
      debugPrint('Préférence de vue : $error');
    }
  }

  Future<void> _load(DateTime day) {
    final profile = context.read<AuthProvider>().profile;
    return context.read<ScheduleProvider>().loadWeek(
      day,
      teacherId: profile?.role == UserRole.teacher ? profile!.id : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedule = context.watch<ScheduleProvider>();
    final profile = context.watch<AuthProvider>().profile;
    final role = profile?.role ?? UserRole.student;
    final weekStart = Dates.startOfWeek(_focused);

    final subtitle = switch (role) {
      UserRole.student => 'Séances de votre groupe',
      UserRole.teacher => 'Vos séances',
      UserRole.director => 'Toutes les séances de l\'établissement',
    };

    return RefreshIndicator(
      onRefresh: () => _load(_focused),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageTitle(
            role == UserRole.teacher ? 'Mes séances' : 'Emploi du temps',
            subtitle: subtitle,
            trailing: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Jour')),
                ButtonSegment(value: true, label: Text('Semaine')),
              ],
              selected: {_weekView},
              onSelectionChanged: (value) => _saveView(value.first),
            ),
          ),
          Card(
            child: TableCalendar<SessionItem>(
              locale: 'fr_FR',
              firstDay: DateTime(2024, 1, 1),
              lastDay: DateTime(2030, 12, 31),
              focusedDay: _focused,
              calendarFormat: CalendarFormat.week,
              availableCalendarFormats: const {CalendarFormat.week: 'Semaine'},
              startingDayOfWeek: StartingDayOfWeek.monday,
              headerStyle: const HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
              ),
              selectedDayPredicate: (day) => Dates.sameDay(day, _selected),
              eventLoader: schedule.sessionsOn,
              onDaySelected: (selected, focused) {
                setState(() {
                  _selected = Dates.dateOnly(selected);
                  _focused = Dates.dateOnly(focused);
                  _weekView = false;
                });
              },
              onPageChanged: (focused) {
                setState(() {
                  _focused = Dates.dateOnly(focused);
                  _selected = Dates.startOfWeek(focused);
                });
                _load(focused);
              },
              calendarBuilders: CalendarBuilders<SessionItem>(
                markerBuilder: (context, day, events) {
                  if (events.isEmpty) return null;
                  return Positioned(
                    bottom: 4,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final event in events.take(4))
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: event.cancelled
                                  ? Colors.grey
                                  : colorFromHex(event.subjectColor),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton.icon(
                onPressed: () {
                  final today = Dates.dateOnly(DateTime.now());
                  setState(() {
                    _focused = today;
                    _selected = today;
                  });
                  _load(today);
                },
                icon: const Icon(Icons.today),
                label: const Text('Aujourd\'hui'),
              ),
              const Spacer(),
              if (schedule.loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          CacheNotice(visible: schedule.fromCache, savedAt: schedule.savedAt),
          ErrorText(schedule.error, onRetry: () => _load(_focused)),
          if (_weekView)
            for (var offset = 0; offset < 7; offset++)
              ..._daySection(
                context,
                weekStart.add(Duration(days: offset)),
                schedule,
                role,
                showEmpty: false,
              )
          else
            ..._daySection(context, _selected, schedule, role, showEmpty: true),
          if (_weekView && schedule.sessions.isEmpty && !schedule.loading)
            const EmptyState(
              message: 'Aucune séance cette semaine.',
              icon: Icons.event_available_outlined,
            ),
        ],
      ),
    );
  }

  List<Widget> _daySection(
    BuildContext context,
    DateTime day,
    ScheduleProvider schedule,
    UserRole role, {
    required bool showEmpty,
  }) {
    final sessions = schedule.sessionsOn(day);
    if (sessions.isEmpty && !showEmpty) return const [];
    final capitalized = Dates.day(day);
    return [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Text(
          capitalized[0].toUpperCase() + capitalized.substring(1),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      if (sessions.isEmpty)
        const EmptyState(
          message: 'Aucune séance ce jour.',
          icon: Icons.event_available_outlined,
        )
      else
        for (final session in sessions)
          SessionTile(session: session, role: role),
    ];
  }
}

/// Une séance dans une liste, avec la couleur de sa matière.
class SessionTile extends StatelessWidget {
  const SessionTile({super.key, required this.session, required this.role});

  final SessionItem session;
  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(session.subjectColor);
    final theme = Theme.of(context);
    final record = role == UserRole.student
        ? context.watch<AttendanceProvider>().recordFor(session.id)
        : null;
    final details = [
      session.timeRange,
      if (session.roomName.isNotEmpty) session.roomName,
      if (role != UserRole.student) session.groupLabel,
      if (role != UserRole.teacher && session.teacherName.isNotEmpty)
        session.teacherName,
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            context.push('${role.prefix}/seance/${session.id}', extra: session),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: session.cancelled ? Colors.grey : color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.subjectName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          decoration: session.cancelled
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        details,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: session.cancelled
                      ? LabelChip('Annulée', color: theme.colorScheme.outline)
                      : role == UserRole.student &&
                            (record != null || !session.date.isAfter(DateTime.now()))
                      ? StatusChip(record?.status, dense: true)
                      : const Icon(Icons.chevron_right),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
