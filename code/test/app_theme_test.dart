import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/app/theme/app_theme.dart';
import 'package:tennis_booking/app/theme/rali_colors.dart';
import 'package:tennis_booking/core/ui/sun.dart';

void main() {
  test('tema do cliente usa a cal como fundo e a tinta de ferro como ação', () {
    final theme = AppTheme.dia();

    expect(theme.scaffoldBackgroundColor, RaliColors.cal);
    expect(theme.colorScheme.primary, RaliColors.ferro);
    expect(theme.colorScheme.secondary, RaliColors.sinal);
    expect(theme.colorScheme.brightness, Brightness.light);
  });

  test('tema do proprietário é a noite: ferro de fundo e giz como ação', () {
    final theme = AppTheme.noite();

    expect(theme.scaffoldBackgroundColor, RaliColors.ferro);
    expect(theme.colorScheme.primary, RaliColors.giz);
    expect(theme.colorScheme.brightness, Brightness.dark);
  });

  test('títulos usam a fonte de exibição e o corpo usa a fonte de texto', () {
    final text = AppTheme.dia().textTheme;

    expect(text.headlineLarge?.fontFamily, AppTheme.displayFont);
    expect(text.bodyLarge?.fontFamily, AppTheme.bodyFont);
  });

  group('sol', () {
    test(
      'a sombra é comprida de manhã e no fim da tarde, curta ao meio-dia',
      () {
        expect(const Sun(7).length, greaterThan(12));
        expect(const Sun(12.5).length, lessThan(1));
        expect(const Sun(17.9).length, greaterThan(10));
      },
    );

    test('de manhã a sombra cai para a esquerda e à tarde para a direita', () {
      expect(const Sun(8).dx, isNegative);
      expect(const Sun(16).dx, isPositive);
    });

    test('os refletores acendem depois das 18h', () {
      expect(const Sun(15).night, 0);
      expect(const Sun(17.5).isNight, isFalse);
      expect(const Sun(20).night, 1);
      expect(const Sun(20).isNight, isTrue);
    });
  });
}
