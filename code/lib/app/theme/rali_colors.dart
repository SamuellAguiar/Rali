import 'package:flutter/material.dart';

/// Cores do app (ver docs/prototipo/README.md).
abstract final class RaliColors {
  /// Fundo das telas do cliente.
  static const cal = Color(0xFFECECE6);

  /// Campos, abas e horários livres.
  static const cal2 = Color(0xFFDDDDD4);

  /// Linhas da quadra e texto sobre fundo escuro.
  static const giz = Color(0xFFF4F1E8);

  /// Texto e fundos escuros.
  static const ferro = Color(0xFF17191F);
  static const ferro2 = Color(0xFF21252D);
  static const ferro3 = Color(0xFF30353F);

  /// Destaque: horário marcado, foco e botão de marcar.
  static const sinal = Color(0xFF2257D6);

  /// Cancelamento e erros.
  static const perigo = Color(0xFFA6261C);

  /// Texto secundário sobre fundo claro.
  static const textoSuave = Color(0xFF4A4E57);

  /// Texto secundário sobre fundo escuro.
  static const textoNoite = Color(0xFFB9BDC6);

  /// Sombra desenhada sobre o piso (usada com transparência).
  static const sombra = Color(0xFF0E0A08);

  /// Fundo noturno da quadra.
  static const noite = Color(0xFF0A1024);
}

/// Cor de cada tipo de piso. O texto sobre o piso usa [RaliColors.ferro].
abstract final class RaliPisos {
  /// Saibro (quadra "Ouro").
  static const ouro = Color(0xFFD8703A);
  static const ouroSombra = Color(0xFF9C4219);

  /// Piso rápido (quadra "Pedra-sabão").
  static const pedraSabao = Color(0xFF86A6A0);
  static const pedraSabaoSombra = Color(0xFF4E6E69);

  /// Grama sintética (quadra "Itacolomi").
  static const itacolomi = Color(0xFFA3B04A);
  static const itacolomiSombra = Color(0xFF66731F);
}
