import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/rali_colors.dart';
import 'responsive.dart';
import 'sun.dart';

/// Layout das telas de login e cadastro do proprietário: a quadra no topo (no
/// celular) ou à esquerda (no computador) e o formulário.
class NightScaffold extends StatelessWidget {
  const NightScaffold({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );

    return Theme(
      data: AppTheme.noite(),
      child: Scaffold(
        backgroundColor: RaliColors.ferro,
        body: context.isDesktop
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: ColoredBox(
                        color: RaliPisos.ouro,
                        child: CustomPaint(
                          painter: SunCourtPainter(
                            ground: RaliPisos.ouro,
                            hour: 19.5,
                            portrait: true,
                            cover: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 560,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(48),
                        child: form,
                      ),
                    ),
                  ),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  children: [
                    Container(
                      color: RaliPisos.ouro,
                      padding: EdgeInsets.only(
                        top: MediaQuery.paddingOf(context).top,
                      ),
                      child: const SunCourt(ground: RaliPisos.ouro, hour: 19.5),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        22,
                        20,
                        32 + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: Center(child: form),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
