import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../../../core/constants/booking_rules.dart';
import 'booking_failures.dart';
import 'slot_ref.dart';

/// Regras puras (sem banco) do agendamento: validação e códigos.
abstract final class BookingPolicy {
  // Sem 0/O e 1/I para o código não ser confundido ao ser ditado ou digitado.
  static const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const codePrefix = 'TN-';

  /// Caracteres depois do `TN-`: 16 de um alfabeto de 32 (80 bits), para o
  /// código não ser adivinhado.
  static const codeLength = 16;
  static const _groupLength = 4;

  /// Gera um código como `TN-4K7Q-9XM2-B3HD-PW6A`.
  static String generateCode(Random random) {
    final chars = List.generate(
      codeLength,
      (_) => _codeAlphabet[random.nextInt(_codeAlphabet.length)],
    );
    return _format(chars.join());
  }

  /// Aceita `tn4k7q9xm2b3hdpw6a`, `TN-4K7Q-9XM2-B3HD-PW6A`, com espaços...
  /// e devolve `TN-4K7Q-9XM2-B3HD-PW6A`. Devolve `null` se o texto não puder
  /// ser um código.
  static String? normalizeCode(String input) {
    final clean = input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (!clean.startsWith('TN') || clean.length != 2 + codeLength) return null;
    final body = clean.substring(2);
    if (body.split('').any((c) => !_codeAlphabet.contains(c))) return null;
    return _format(body);
  }

  static String _format(String body) {
    final groups = [
      for (var i = 0; i < body.length; i += _groupLength)
        body.substring(i, i + _groupLength),
    ];
    return '$codePrefix${groups.join('-')}';
  }

  /// SHA-256 do código, em hexadecimal. É o que fica nos documentos públicos.
  static String codeHash(String code) =>
      sha256.convert(utf8.encode(code)).toString();

  /// Só dígitos, sem o `55` do país. Devolve `null` se não tiver DDD + número.
  static String? normalizePhone(String input) {
    var digits = input.replaceAll(RegExp(r'\D'), '');
    if ((digits.length == 12 || digits.length == 13) &&
        digits.startsWith('55')) {
      digits = digits.substring(2);
    }
    if (digits.length != 10 && digits.length != 11) return null;
    if (digits.startsWith('0')) return null;
    return digits;
  }

  /// "Nome completo": pelo menos duas palavras.
  static String? normalizeName(String input) {
    final name = input.trim().replaceAll(RegExp(r'\s+'), ' ');
    final words = name.split(' ');
    if (words.length < 2 || words.any((w) => w.length < 2)) return null;
    if (name.length > 80) return null;
    return name;
  }

  /// `true` se o horário já começou.
  static bool isPast(SlotRef slot, DateTime now) => !slot.start.isAfter(now);

  /// `true` se a hora está dentro do expediente.
  static bool isWithinOpeningHours(SlotRef slot) =>
      slot.hour >= BookingRules.openingHour &&
      slot.hour < BookingRules.closingHour;

  /// Valida e normaliza os dados do cliente; lança [InvalidBookingData].
  static ({String name, String phone}) validateClient({
    required String name,
    required String phone,
  }) {
    final cleanName = normalizeName(name);
    if (cleanName == null) {
      throw const InvalidBookingData('Informe seu nome completo.');
    }
    final cleanPhone = normalizePhone(phone);
    if (cleanPhone == null) {
      throw const InvalidBookingData('Informe um telefone com DDD.');
    }
    return (name: cleanName, phone: cleanPhone);
  }
}
