import 'package:workshop2/models/user_role.dart';

abstract final class AppRoutes {
  static const splash = '/';
  static const login = '/connexion';
  static const accountProblem = '/compte-incomplet';
}

class RedirectDecision {
  const RedirectDecision({
    required this.initializing,
    required this.authenticated,
    required this.blocked,
    required this.location,
    this.role,
  });

  final bool initializing;
  final bool authenticated;
  final bool blocked;
  final String location;
  final UserRole? role;
}

String? resolveRedirect(RedirectDecision decision) {
  if (decision.initializing) {
    return decision.location == AppRoutes.splash ? null : AppRoutes.splash;
  }
  if (!decision.authenticated) {
    return decision.location == AppRoutes.login ? null : AppRoutes.login;
  }
  if (decision.blocked || decision.role == null) {
    return decision.location == AppRoutes.accountProblem
        ? null
        : AppRoutes.accountProblem;
  }

  final home = decision.role!.homePath;
  final prefix = decision.role!.prefix;
  if (decision.location == AppRoutes.splash ||
      decision.location == AppRoutes.login ||
      decision.location == AppRoutes.accountProblem) {
    return home;
  }
  if (decision.location == prefix || decision.location.startsWith('$prefix/')) {
    return null;
  }
  return home;
}
