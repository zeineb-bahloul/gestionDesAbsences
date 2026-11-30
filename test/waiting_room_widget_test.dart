import 'package:flutter_test/flutter_test.dart';
import 'package:workshop2/core/router/auth_redirect.dart';
import 'package:workshop2/models/user_role.dart';

void main() {
  group('resolveRedirect', () {
    test('keeps the splash while auth initializes', () {
      const decision = RedirectDecision(
        initializing: true,
        authenticated: false,
        blocked: false,
        location: AppRoutes.splash,
      );
      expect(resolveRedirect(decision), isNull);
    });

    test('sends unauthenticated users to login', () {
      const decision = RedirectDecision(
        initializing: false,
        authenticated: false,
        blocked: false,
        location: '/directeur',
      );
      expect(resolveRedirect(decision), AppRoutes.login);
    });

    test('sends a student away from a director route', () {
      const decision = RedirectDecision(
        initializing: false,
        authenticated: true,
        blocked: false,
        location: '/directeur/administration',
        role: UserRole.student,
      );
      expect(resolveRedirect(decision), UserRole.student.homePath);
    });

    test('allows a director within the director area', () {
      const decision = RedirectDecision(
        initializing: false,
        authenticated: true,
        blocked: false,
        location: '/directeur/administration/classes',
        role: UserRole.director,
      );
      expect(resolveRedirect(decision), isNull);
    });

    test('sends a signed in account without a profile to the problem page', () {
      const decision = RedirectDecision(
        initializing: false,
        authenticated: true,
        blocked: true,
        location: '/connexion',
      );
      expect(resolveRedirect(decision), AppRoutes.accountProblem);
    });
  });
}
