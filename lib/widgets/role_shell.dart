import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/auth_provider.dart';
import 'package:workshop2/providers/notification_provider.dart';
import 'package:workshop2/widgets/sync_indicator.dart';

class NavItem {
  const NavItem(
    this.label,
    this.path,
    this.icon,
    this.selectedIcon, {
    this.primary = false,
  });

  final String label;

  /// Chemin relatif au préfixe du rôle ('' = accueil).
  final String path;
  final IconData icon;
  final IconData selectedIcon;

  /// Affiché dans la barre du bas sur téléphone.
  final bool primary;
}

/// Menus différents selon le rôle (US-02).
List<NavItem> navItemsFor(UserRole role) => switch (role) {
  UserRole.student => const [
    NavItem('Accueil', '', Icons.dashboard_outlined, Icons.dashboard, primary: true),
    NavItem('Emploi du temps', '/emploi-du-temps', Icons.calendar_month_outlined, Icons.calendar_month, primary: true),
    NavItem('Présences', '/presences', Icons.fact_check_outlined, Icons.fact_check, primary: true),
    NavItem('Réclamations', '/reclamations', Icons.report_outlined, Icons.report, primary: true),
    NavItem('Notifications', '/notifications', Icons.notifications_outlined, Icons.notifications),
    NavItem('Profil', '/profil', Icons.person_outline, Icons.person),
  ],
  UserRole.teacher => const [
    NavItem('Accueil', '', Icons.dashboard_outlined, Icons.dashboard, primary: true),
    NavItem('Séances', '/emploi-du-temps', Icons.calendar_month_outlined, Icons.calendar_month, primary: true),
    NavItem('Réclamations', '/reclamations', Icons.report_outlined, Icons.report, primary: true),
    NavItem('Notifications', '/notifications', Icons.notifications_outlined, Icons.notifications),
    NavItem('Profil', '/profil', Icons.person_outline, Icons.person),
  ],
  UserRole.director => const [
    NavItem('Accueil', '', Icons.dashboard_outlined, Icons.dashboard, primary: true),
    NavItem('Administration', '/administration', Icons.settings_outlined, Icons.settings, primary: true),
    NavItem('Calendrier', '/emploi-du-temps', Icons.calendar_month_outlined, Icons.calendar_month),
    NavItem('Supervision', '/supervision', Icons.table_chart_outlined, Icons.table_chart, primary: true),
    NavItem('Litiges', '/litiges', Icons.gavel_outlined, Icons.gavel, primary: true),
    NavItem('Audit', '/audit', Icons.history_outlined, Icons.history),
    NavItem('Notifications', '/notifications', Icons.notifications_outlined, Icons.notifications),
    NavItem('Profil', '/profil', Icons.person_outline, Icons.person),
  ],
};

class RoleShell extends StatelessWidget {
  const RoleShell({super.key, required this.child});

  final Widget child;

  /// Index de l'entrée dont le chemin correspond le mieux à l'emplacement.
  static int selectedIndex(List<NavItem> items, String prefix, String location) {
    var best = 0;
    var bestLength = -1;
    for (var index = 0; index < items.length; index++) {
      final path = '$prefix${items[index].path}';
      final matches = location == path ||
          (items[index].path.isNotEmpty && location.startsWith('$path/'));
      if (matches && path.length > bestLength) {
        best = index;
        bestLength = path.length;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final online = context.watch<ConnectivityService>().online;
    final unread = context.watch<NotificationProvider>().unreadCount;
    final profile = auth.profile;
    final location = GoRouterState.of(context).uri.path;
    final wide = MediaQuery.sizeOf(context).width >= 840;

    if (profile == null) {
      return Scaffold(body: child);
    }

    final role = profile.role;
    final prefix = role.prefix;
    final items = navItemsFor(role);
    final selected = selectedIndex(items, prefix, location);
    final primary = [
      for (var index = 0; index < items.length; index++)
        if (items[index].primary) index,
    ];
    final hasMore = primary.length < items.length;
    final router = GoRouter.of(context);
    final canPop = router.canPop();

    void goTo(int index) => context.go('$prefix${items[index].path}');

    Widget withBadge(NavItem item, IconData icon) {
      if (item.path != '/notifications' || unread == 0) return Icon(icon);
      return Badge(label: Text('$unread'), child: Icon(icon));
    }

    final body = Column(
      children: [
        if (!online)
          Material(
            color: Theme.of(context).colorScheme.tertiaryContainer,
            child: const SafeArea(
              top: false,
              bottom: false,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.cloud_off, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Hors ligne : affichage des données enregistrées. Vos déclarations partiront au retour du réseau.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(child: child),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        leading: canPop
            ? BackButton(onPressed: () => router.pop())
            : null,
        automaticallyImplyLeading: !wide,
        title: Text('Assiduité · ${role.label}'),
        actions: [
          const SyncIndicator(),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.go('$prefix/notifications'),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: auth.signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      drawer: wide || !hasMore
          ? null
          : NavigationDrawer(
              selectedIndex: selected,
              onDestinationSelected: (index) {
                Navigator.pop(context);
                goTo(index);
              },
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 20, 16, 12),
                  child: Text(
                    profile.fullName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final item in items)
                  NavigationDrawerDestination(
                    icon: withBadge(item, item.icon),
                    selectedIcon: withBadge(item, item.selectedIcon),
                    label: Text(item.label),
                  ),
              ],
            ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: selected,
                  onDestinationSelected: goTo,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final item in items)
                      NavigationRailDestination(
                        icon: withBadge(item, item.icon),
                        selectedIcon: withBadge(item, item.selectedIcon),
                        label: Text(item.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: wide
          ? null
          : Builder(
              builder: (context) {
                final barIndex = primary.indexOf(selected);
                return NavigationBar(
                  selectedIndex: barIndex >= 0 ? barIndex : primary.length,
                  onDestinationSelected: (index) {
                    if (index < primary.length) {
                      goTo(primary[index]);
                    } else {
                      Scaffold.of(context).openDrawer();
                    }
                  },
                  destinations: [
                    for (final index in primary)
                      NavigationDestination(
                        icon: withBadge(items[index], items[index].icon),
                        selectedIcon: withBadge(
                          items[index],
                          items[index].selectedIcon,
                        ),
                        label: items[index].label,
                      ),
                    if (hasMore)
                      const NavigationDestination(
                        icon: Icon(Icons.menu),
                        label: 'Plus',
                      ),
                  ],
                );
              },
            ),
    );
  }
}
