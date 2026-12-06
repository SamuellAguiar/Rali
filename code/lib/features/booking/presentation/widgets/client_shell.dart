import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../core/ui/rali_wordmark.dart';
import '../../../../core/ui/responsive.dart';
import '../../../../core/ui/shadow_tab_bar.dart';
import '../../../../core/ui/sun.dart';
import '../../../venue/application/venue_providers.dart';

/// Estrutura das telas do cliente: abas embaixo no celular, barra no topo no
/// computador.
class ClientShell extends ConsumerWidget {
  const ClientShell({
    super.key,
    required this.location,
    required this.venueId,
    required this.child,
  });

  final String location;
  final String venueId;
  final Widget child;

  static const _labels = ['Reservar', 'Minhas reservas'];

  void _select(BuildContext context, int i) => context.go(
    i == 0 ? AppRoutes.venueHome(venueId) : AppRoutes.bookingLookup(venueId),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = location.endsWith('/consultar') ? 1 : 0;

    if (!context.isDesktop) {
      return Scaffold(
        backgroundColor: RaliColors.cal,
        body: SafeArea(bottom: false, child: child),
        bottomNavigationBar: ShadowTabBar(
          currentIndex: index,
          labels: _labels,
          onSelected: (i) => _select(context, i),
        ),
      );
    }

    final venueCount = ref.watch(venuesProvider).value?.length ?? 0;
    return Scaffold(
      backgroundColor: RaliColors.cal,
      body: Column(
        children: [
          Material(
            color: RaliColors.cal2,
            child: SizedBox(
              height: 68,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Row(
                  children: [
                    // A sombra da marca acompanha o sol, numa camada própria.
                    RepaintBoundary(
                      child: SunSweep(
                        builder: (context, hour) =>
                            RaliWordmark(size: 28, hour: hour),
                      ),
                    ),
                    const SizedBox(width: 32),
                    for (final (i, label) in _labels.indexed)
                      _TopTab(
                        label: label,
                        selected: i == index,
                        onTap: () => _select(context, i),
                      ),
                    const Spacer(),
                    if (venueCount > 1)
                      TextButton(
                        onPressed: () => context.go(AppRoutes.venues),
                        child: const Text('Trocar de espaço'),
                      ),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.adminLogin),
                      child: const Text('Sou o proprietário'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? RaliColors.ferro : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Text(
            label,
            style: theme.textTheme.titleMedium?.copyWith(
              color: selected ? RaliColors.ferro : RaliColors.textoSuave,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
