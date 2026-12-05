import 'package:flutter/services.dart';

/// Formata o telefone enquanto digita: `(31) 98812-3401`.
class PhoneTextFormatter extends TextInputFormatter {
  const PhoneTextFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 11) digits = digits.substring(0, 11);
    final formatted = format(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  static String format(String digits) {
    if (digits.isEmpty) return '';
    final buffer = StringBuffer('(');
    buffer.write(digits.substring(0, digits.length < 2 ? digits.length : 2));
    if (digits.length < 3) return buffer.toString();
    buffer.write(') ');
    final split = digits.length > 10 ? 7 : 6;
    buffer.write(
      digits.substring(2, digits.length < split ? digits.length : split),
    );
    if (digits.length > split) {
      buffer
        ..write('-')
        ..write(digits.substring(split));
    }
    return buffer.toString();
  }
}
