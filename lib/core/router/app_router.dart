import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:workshop2/core/router/auth_redirect.dart';
import 'package:workshop2/features/attendance/student_history_screen.dart';
import 'package:workshop2/features/authentication/account_problem_screen.dart';
import 'package:workshop2/features/authentication/login_screen.dart';
import 'package:workshop2/features/authentication/splash_screen.dart';
import 'package:workshop2/features/complaints/complaints_screen.dart';
import 'package:workshop2/features/director/admin/accounts_screen.dart';
import 'package:workshop2/features/director/admin/admin_home_screen.dart';
import 'package:workshop2/features/director/admin/classes_screen.dart';
import 'package:workshop2/features/director/admin/groups_screen.dart';
import 'package:workshop2/features/director/admin/relationships_screen.dart';
import 'package:workshop2/features/director/admin/rooms_screen.dart';
import 'package:workshop2/features/director/admin/subjects_screen.dart';
import 'package:workshop2/features/director/audit_screen.dart';
import 'package:workshop2/features/director/supervision_screen.dart';
import 'package:workshop2/features/director/timetable_admin_screen.dart';
import 'package:workshop2/features/home/home_screen.dart';
import 'package:workshop2/features/notifications/notifications_screen.dart';
import 'package:workshop2/features/profile/profile_screen.dart';
import 'package:workshop2/features/timetable/calendar_screen.dart';
import 'package:workshop2/features/timetable/session_detail_screen.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/auth_provider.dart';
import 'package:workshop2/widgets/role_shell.dart';

GoRoute _page(String path, Widget Function(GoRouterState state) build) {
  return GoRoute(path: path, builder: (context, state) => build(state));
}

/// Routes communes aux trois espaces.
List<GoRoute> _commonRoutes(UserRole role) {
  final prefix = role.prefix;
  return [
    _page(prefix, (_) => const HomeScreen()),
    _page('$prefix/emploi-du-temps', (_) => const CalendarScreen()),
    _page(
      '$prefix/seance/:id',
      (state) => SessionDetailScreen(
        sessionId: state.pathParameters['id']!,
        initial: state.extra is SessionItem ? state.extra as SessionItem : null,
      ),
    ),
    _page('$prefix/notifications', (_) => const NotificationsScreen()),
    _page('$prefix/profil', (_) => const ProfileScreen()),
  ];
}

GoRouter createRouter(AuthProvider auth) {
  const admin = '/directeur/administration';
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: auth,
    redirect: (context, state) {
      return resolveRedirect(
        RedirectDecision(
          initializing: auth.initializing || auth.loadingProfile,
          authenticated: auth.hasSession,
          blocked: auth.profileMissing || auth.profileError != null,
          role: auth.profile?.role,
          location: state.matchedLocation,
        ),
      );
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.accountProblem,
        builder: (context, state) => const AccountProblemScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => RoleShell(child: child),
        routes: [
          // Étudiant
          ..._commonRoutes(UserRole.student),
          _page('/etudiant/presences', (_) => const StudentHistoryScreen()),
          _page('/etudiant/reclamations', (_) => const ComplaintsScreen()),

          // Enseignant
          ..._commonRoutes(UserRole.teacher),
          _page('/enseignant/reclamations', (_) => const ComplaintsScreen()),

          // Directeur
          ..._commonRoutes(UserRole.director),
          _page('/directeur/supervision', (_) => const SupervisionScreen()),
          _page('/directeur/litiges', (_) => const ComplaintsScreen()),
          _page('/directeur/audit', (_) => const AuditScreen()),
          _page(admin, (_) => const AdminHomeScreen()),
          _page('$admin/classes', (_) => const ClassesScreen()),
          _page('$admin/groupes', (_) => const GroupsScreen()),
          _page('$admin/matieres', (_) => const SubjectsScreen()),
          _page('$admin/salles', (_) => const RoomsScreen()),
          _page('$admin/comptes', (_) => const AccountsScreen()),
          _page(
            '$admin/inscriptions',
            (_) => const RelationshipsScreen(enrollments: true),
          ),
          _page(
            '$admin/affectations',
            (_) => const RelationshipsScreen(enrollments: false),
          ),
          _page('$admin/emploi-du-temps', (_) => const TimetableAdminScreen()),
        ],
      ),
    ],
  );
}
