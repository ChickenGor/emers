import 'package:flutter/services.dart';

/// Formats Malaysian phone numbers into a readable format.
/// e.g. 011-XXXX XXXX or 01X-XXX XXXX
class PhoneNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String text = newValue.text;
    if (text.isEmpty) return newValue;

    String digits = text.replaceAll(RegExp(r'\D'), '');
    String formatted = '';

    if (digits.startsWith('011')) {
      // 011-XXXX XXXX
      if (digits.length <= 3) {
        formatted = digits;
      } else if (digits.length <= 7) {
        formatted = '${digits.substring(0, 3)}-${digits.substring(3)}';
      } else {
        formatted =
            '${digits.substring(0, 3)}-${digits.substring(3, 7)} ${digits.substring(7, digits.length > 11 ? 11 : digits.length)}';
      }
    } else {
      // 01X-XXX XXXX
      if (digits.length <= 3) {
        formatted = digits;
      } else if (digits.length <= 6) {
        formatted = '${digits.substring(0, 3)}-${digits.substring(3)}';
      } else {
        formatted =
            '${digits.substring(0, 3)}-${digits.substring(3, 6)} ${digits.substring(6, digits.length > 10 ? 10 : digits.length)}';
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
