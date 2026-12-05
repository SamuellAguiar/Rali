import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../core/ui/cut_border.dart';
import '../../../../core/ui/rali_wordmark.dart';
import '../../../../core/ui/responsive.dart';
import '../../application/venue_providers.dart';
import '../../domain/venue.dart';

/// Escolha do espaço. Com um único espaço publicado, segue direto para ele.
class VenuesPage extends ConsumerWidget {
  const VenuesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final venues = ref.watch(venuesProvider);

    // Com um só espaço não há o que escolher. `replace` troca a entrada do
    // histórico, para o botão voltar não cair aqui de novo.
    final only = venues.value?.length == 1 ? venues.value!.single : null;
    if (only != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.replace(AppRoutes.venueHome(only.id));
      });
    }

    return Scaffold(
      backgroundColor: RaliColors.cal,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          children: [
            MaxWidth(
              width: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: RaliWordmark(size: 40, hour: 16),
                  ),
                  const SizedBox(height: 26),
                  Semantics(
                    header: true,
                    child: Text(
                      'Onde você quer jogar?',
                      style: theme.textTheme.headlineLarge,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Escolha o espaço para ver as quadras e os horários.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: RaliColors.textoSuave,
                    ),
                  ),
                  const SizedBox(height: 24),
                  venues.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, _) => const _Notice(
                      title: 'Não foi possível carregar os espaços.',
                      detail: 'Verifique sua conexão e tente de novo.',
                    ),
                    data: (list) => list.isEmpty
                        ? const _Notice(
                            title: 'Nenhum espaço cadastrado ainda.',
                            detail: 'Se você é proprietário, crie o seu espaço abaixo.',
                          )
                        : Column(
                            children: [
                              for (final venue in list) ...[
                                _VenueCard(venue: venue),
                                const SizedBox(height: 8),
                              ],
                            ],
                          ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => context.go(AppRoutes.adminLogin),
                      child: const Text('Sou o proprietário'),
                    ),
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

class _VenueCard extends StatelessWidget {
  const _VenueCard({required this.venue});

  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: venue.address.isEmpty
          ? venue.name
          : '${venue.name}, ${venue.address}',
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: const CutCornerBorder(cut: 22)),
        child: Material(
          color: RaliPisos.ouro,
          child: InkWell(
            onTap: () => context.go(AppRoutes.venueHome(venue.id)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            venue.name,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: RaliColors.ferro,
                            ),
                          ),
                          if (venue.address.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              venue.address,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: RaliColors.ferro,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward, color: RaliColors.ferro),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      color: RaliColors.cal2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            detail,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: RaliColors.textoSuave,
            ),
          ),
        ],
      ),
    );
  }
}
