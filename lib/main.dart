import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/config/supabase_env.dart';
import 'package:workshop2/core/router/app_router.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/core/services/local_database.dart';
import 'package:workshop2/core/services/sync_service.dart';
import 'package:workshop2/core/theme/app_theme.dart';
import 'package:workshop2/providers/admin_provider.dart';
import 'package:workshop2/providers/attendance_provider.dart';
import 'package:workshop2/providers/auth_provider.dart';
import 'package:workshop2/providers/complaint_provider.dart';
import 'package:workshop2/providers/dashboard_provider.dart';
import 'package:workshop2/providers/notification_provider.dart';
import 'package:workshop2/providers/schedule_provider.dart';
import 'package:workshop2/repositories/attendance_repository.dart';
import 'package:workshop2/repositories/complaint_repository.dart';
import 'package:workshop2/repositories/notification_repository.dart';
import 'package:workshop2/repositories/schedule_repository.dart';
import 'package:workshop2/repositories/supabase_admin_repository.dart';
import 'package:workshop2/repositories/supabase_auth_repository.dart';
import 'package:workshop2/repositories/supabase_profile_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR');

  SupabaseEnv? env;
  try {
    await dotenv.load(fileName: '.env');
    env = SupabaseEnv.fromMap(dotenv.env);
  } catch (error) {
    env = null;
  }

  if (env == null) {
    runApp(const MissingConfigApp());
    return;
  }

  await Supabase.initialize(url: env.url, publishableKey: env.anonKey);
  final client = Supabase.instance.client;

  // Hors ligne : base SQLite locale, état du réseau, file de synchro.
  final database = LocalDatabase();
  await database.open();
  final connectivity = ConnectivityService();
  await connectivity.start();
  final reader = CachedReader(database, connectivity);
  final sync = SyncService(
    database: database,
    connectivity: connectivity,
    client: client,
  );

  final adminRepository = SupabaseAdminRepository(client);
  final scheduleRepository = ScheduleRepository(client, reader);

  final services = AppServices(
    connectivity: connectivity,
    sync: sync,
    auth: AuthProvider(
      authRepository: SupabaseAuthRepository(client),
      profileRepository: CachedProfileRepository(
        SupabaseProfileRepository(client),
        database,
        client,
      ),
    ),
    admin: AdminProvider(adminRepository),
    schedule: ScheduleProvider(scheduleRepository, adminRepository),
    attendance: AttendanceProvider(
      AttendanceRepository(client, reader),
      scheduleRepository,
      sync,
    ),
    complaints: ComplaintProvider(
      ComplaintRepository(client, reader),
      sync,
      connectivity,
    ),
    notifications: NotificationProvider(NotificationRepository(client, reader)),
    dashboard: DashboardProvider(
      StatsRepository(client, reader),
      scheduleRepository,
    ),
    directorTools: DirectorToolsProvider(
      AuditRepository(client),
      adminRepository,
    ),
  );

  runApp(AttendanceApp(services: services));
  await sync.start();
}

/// Tous les objets partagés par l'application.
class AppServices {
  AppServices({
    required this.connectivity,
    required this.sync,
    required this.auth,
    required this.admin,
    required this.schedule,
    required this.attendance,
    required this.complaints,
    required this.notifications,
    required this.dashboard,
    required this.directorTools,
  });

  final ConnectivityService connectivity;
  final SyncService sync;
  final AuthProvider auth;
  final AdminProvider admin;
  final ScheduleProvider schedule;
  final AttendanceProvider attendance;
  final ComplaintProvider complaints;
  final NotificationProvider notifications;
  final DashboardProvider dashboard;
  final DirectorToolsProvider directorTools;

  String? _userId;

  /// Démarre ou arrête ce qui dépend du compte connecté.
  void onAuthChanged() {
    final userId = auth.profile?.id;
    if (userId == _userId) return;
    _userId = userId;
    if (userId == null) {
      notifications.stop();
      attendance.clear();
      complaints.clear();
      dashboard.clear();
    } else {
      notifications.start(userId);
      sync.flush();
    }
  }

  void dispose() {
    for (final notifier in <ChangeNotifier>[
      auth,
      admin,
      schedule,
      attendance,
      complaints,
      notifications,
      dashboard,
      directorTools,
      sync,
      connectivity,
    ]) {
      notifier.dispose();
    }
  }
}

class AttendanceApp extends StatefulWidget {
  const AttendanceApp({super.key, required this.services});

  final AppServices services;

  @override
  State<AttendanceApp> createState() => _AttendanceAppState();
}

class _AttendanceAppState extends State<AttendanceApp> {
  late final _router = createRouter(widget.services.auth);

  @override
  void initState() {
    super.initState();
    widget.services.auth.addListener(widget.services.onAuthChanged);
    widget.services.onAuthChanged();
  }

  @override
  void dispose() {
    widget.services.auth.removeListener(widget.services.onAuthChanged);
    _router.dispose();
    widget.services.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ConnectivityService>.value(
          value: services.connectivity,
        ),
        ChangeNotifierProvider<SyncService>.value(value: services.sync),
        ChangeNotifierProvider<AuthProvider>.value(value: services.auth),
        ChangeNotifierProvider<AdminProvider>.value(value: services.admin),
        ChangeNotifierProvider<ScheduleProvider>.value(
          value: services.schedule,
        ),
        ChangeNotifierProvider<AttendanceProvider>.value(
          value: services.attendance,
        ),
        ChangeNotifierProvider<ComplaintProvider>.value(
          value: services.complaints,
        ),
        ChangeNotifierProvider<NotificationProvider>.value(
          value: services.notifications,
        ),
        ChangeNotifierProvider<DashboardProvider>.value(
          value: services.dashboard,
        ),
        ChangeNotifierProvider<DirectorToolsProvider>.value(
          value: services.directorTools,
        ),
      ],
      child: MaterialApp.router(
        title: 'Assiduité',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: _router,
      ),
    );
  }
}

class MissingConfigApp extends StatelessWidget {
  const MissingConfigApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Configuration Supabase manquante. Copiez .env.example vers .env, puis renseignez SUPABASE_URL et SUPABASE_ANON_KEY.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
