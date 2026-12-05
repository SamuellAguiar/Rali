import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../app/theme/rali_motion.dart';
import '../../../../core/ui/rali_wordmark.dart';
import '../../../../core/ui/sun.dart';

/// Abertura: a quadra de saibro vista de cima, a marca "Rali" com a própria
/// sombra e o sol percorrendo o dia, das 7h às 18h.
///
/// Aparece uma vez, quando o app abre na escolha do espaço ou na página de um
/// espaço, e some sozinha em menos de 3 segundos; um toque ou qualquer tecla
/// a pula. Não aparece ao abrir um ingresso ou a área do proprietário, nem com
/// "reduzir movimento" ou leitor de tela ligados.
class IntroGate extends StatefulWidget {
  const IntroGate({super.key, required this.child, this.initialPath});

  final Widget child;

  /// Caminho em que o app abriu. Sem ele, usa o endereço da página.
  final String? initialPath;

  /// A abertura só aparece em `/` e em `/e/<espaço>`.
  static bool opensWithIntro(String path) =>
      path == '/' || RegExp(r'^/e/[^/]+/?$').hasMatch(path);

  @override
  State<IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<IntroGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: RaliMotion.intro,
  );

  /// `null` até a primeira leitura do `MediaQuery`.
  bool? _show;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_show != null) return;
    final media = MediaQuery.of(context);
    _show =
        IntroGate.opensWithIntro(widget.initialPath ?? Uri.base.path) &&
        !media.disableAnimations &&
        !media.accessibleNavigation;
    if (_show!) _c.forward().whenComplete(_dismiss);
  }

  void _dismiss() {
    if (mounted && _show == true) setState(() => _show = false);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_show == true)
          Positioned.fill(
            child: _Intro(progress: _c, onSkip: _dismiss),
          ),
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.progress, required this.onSkip});

  final Animation<double> progress;
  final VoidCallback onSkip;

  /// Parte final da abertura em que ela some aos poucos.
  static const _fadeFrom = 0.85;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        onSkip();
        return KeyEventResult.handled;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSkip,
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: progress,
            builder: (context, _) {
              final t = progress.value;
              final sweep = Curves.easeInOut.transform(
                (t / _fadeFrom).clamp(0.0, 1.0),
              );
              final hour = 7 + 11 * sweep;
              final fade = 1 - ((t - _fadeFrom) / (1 - _fadeFrom)).clamp(0, 1);
              return Opacity(
                opacity: fade.toDouble(),
                // Material: a abertura fica acima do app e precisa do estilo
                // de texto padrão.
                child: Material(
                  color: RaliPisos.ouro,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: SunCourtPainter(
                            ground: RaliPisos.ouro,
                            hour: hour,
                            portrait: size.height > size.width,
                            cover: true,
                          ),
                        ),
                      ),
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Spacer(),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: RaliWordmark(
                                  size: (size.width * 0.31).clamp(80, 180),
                                  hour: hour,
                                ),
                              ),
                              const Spacer(),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 300,
                                ),
                                child: Text(
                                  'Escolha a hora pela sombra.',
                                  style: RaliType.display(
                                    32,
                                    wdth: 92,
                                    height: 1.02,
                                    tracking: -0.3,
                                    color: RaliColors.ferro,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Toque para entrar',
                                style: RaliType.body(
                                  14,
                                  weight: 700,
                                  color: RaliColors.ferro,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
