import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../core/ui/rali_wordmark.dart';
import '../../../../core/ui/responsive.dart';
import '../../../../core/ui/shadow_tab_bar.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../venue/application/venue_providers.dart';
import '../../../venue/presentation/widgets/venue_scope.dart';

/// Estrutura da área do proprietário: abas embaixo no celular e menu lateral
/// no computador, sempre com o tema escuro.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _paths = [
    AppRoutes.adminDashboard,
    AppRoutes.adminBookings,
    AppRoutes.adminCourts,
  ];
  static const _labels = ['Agenda', 'Reservas', 'Quadras'];
  static const _icons = [
    Icons.calendar_view_day_outlined,
    Icons.list_alt_outlined,
    Icons.sports_tennis_outlined,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Cada proprietário só enxerga o espaço da própria conta.
    final venueId = ref.watch(ownerVenueIdProvider).value;
    final index = switch (location) {
      AppRoutes.adminBookings => 1,
      AppRoutes.adminCourts => 2,
      _ => 0,
    };
    if (venueId == null) return const SizedBox.shrink();
    final content = VenueScope(venueId: venueId, child: child);

    return Theme(
      data: AppTheme.noite(),
      child: Builder(
        builder: (context) {
          if (!context.isDesktop) {
            return Scaffold(
              body: SafeArea(bottom: false, child: content),
              bottomNavigationBar: ShadowTabBar(
                dark: true,
                currentIndex: index,
                labels: _labels,
                onSelected: (i) => context.go(_paths[i]),
              ),
            );
          }
          return Scaffold(
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SideMenu(
                  venueId: venueId,
                  index: index,
                  onSelected: (i) => context.go(_paths[i]),
                ),
                Expanded(child: content),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SideMenu extends ConsumerWidget {
  const _SideMenu({
    required this.venueId,
    required this.index,
    required this.onSelected,
  });

  final String venueId;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final venue = ref.watch(venueByIdProvider(venueId)).value;

    return Container(
      width: 248,
      color: RaliColors.ferro2,
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: RaliWordmark(
                size: 30,
                hour: 16,
                color: RaliColors.giz,
                shade: RaliColors.ferro3,
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (venue != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                venue.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
          const SizedBox(height: 22),
          for (final (i, label) in AdminShell._labels.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Semantics(
                button: true,
                selected: i == index,
                child: Material(
                  color: i == index ? RaliColors.giz : Colors.transparent,
                  child: InkWell(
                    onTap: () => onSelected(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            AdminShell._icons[i],
                            size: 20,
                            color: i == index
                                ? RaliColors.ferro
                                : RaliColors.textoNoite,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            label,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: i == index
                                  ? RaliColors.ferro
                                  : RaliColors.giz,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const Spacer(),
          TextButton.icon(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sair'),
          ),
        ],
      ),
    );
  }
}
