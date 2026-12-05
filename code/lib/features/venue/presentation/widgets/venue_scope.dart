import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../booking/application/booking_providers.dart';

/// Define o espaço em uso para tudo o que está abaixo (quadras, horários,
/// reservas, bloqueios). Os provedores leem `venueIdProvider`; sem este widget
/// eles não sabem de qual espaço falar.
///
/// O filho só aparece depois que o espaço foi aplicado, para nenhuma tela
/// consultar o espaço anterior por um quadro.
class VenueScope extends ConsumerStatefulWidget {
  const VenueScope({super.key, required this.venueId, required this.child});

  final String venueId;
  final Widget child;

  @override
  ConsumerState<VenueScope> createState() => _VenueScopeState();
}

class _VenueScopeState extends ConsumerState<VenueScope> {
  @override
  void initState() {
    super.initState();
    _applyAfterBuild();
  }

  @override
  void didUpdateWidget(VenueScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.venueId != widget.venueId) _applyAfterBuild();
  }

  /// Provedores não podem mudar durante o build: aplica no quadro seguinte.
  void _applyAfterBuild() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(venueIdProvider.notifier).select(widget.venueId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(venueIdProvider);
    if (current != widget.venueId) return const SizedBox.shrink();
    return widget.child;
  }
}
