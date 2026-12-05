import 'package:flutter/material.dart';

import '../../app/theme/rali_colors.dart';
import '../../app/theme/rali_motion.dart';

/// Chave liga/desliga.
class SunSwitch extends StatelessWidget {
  const SunSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  /// Lido pelo leitor de tela ("Quadra Ouro ativa").
  final String label;

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      toggled: value,
      label: label,
      onTap: () => onChanged(!value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: ExcludeSemantics(
          child: AnimatedContainer(
            duration: animate ? RaliMotion.press * 2 : Duration.zero,
            width: 76,
            height: 44,
            color: value ? RaliColors.ferro : const Color(0xFF11141A),
            child: AnimatedAlign(
              duration: animate ? RaliMotion.sheet : Duration.zero,
              curve: RaliMotion.sheetCurve,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: AnimatedContainer(
                  duration: animate ? RaliMotion.press * 2 : Duration.zero,
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value ? RaliColors.giz : const Color(0xFF6D7380),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
