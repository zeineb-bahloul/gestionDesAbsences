import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/features/home/dashboards.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/auth_provider.dart';

/// Accueil de chaque espace : le tableau de bord du rôle connecté.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthProvider>().profile;
    if (profile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return switch (profile.role) {
      UserRole.student => StudentDashboard(
        key: ValueKey(profile.id),
        profile: profile,
      ),
      UserRole.teacher => TeacherDashboard(
        key: ValueKey(profile.id),
        profile: profile,
      ),
      UserRole.director => DirectorDashboard(
        key: ValueKey(profile.id),
        profile: profile,
      ),
    };
  }
}
