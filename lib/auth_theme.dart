// auth_theme.dart
import 'package:flutter/material.dart';

class AuthTheme {
  static const Color primaryColor = Color(0xFFE60023); // Pinterest red
  static const Color backgroundColor = Colors.white;
  static const Color textColor = Colors.black87;
  static const Color hintColor = Colors.grey;

  static TextStyle get titleStyle => const TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.bold,
    color: primaryColor,
  );

  static TextStyle get subtitleStyle =>
      const TextStyle(fontSize: 16, color: hintColor);

  static InputDecoration inputDecoration(
    String hintText, {
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: hintColor),
      filled: true,
      fillColor: Colors.grey[100],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      suffixIcon: suffixIcon,
    );
  }

  static ButtonStyle get elevatedButtonStyle => ElevatedButton.styleFrom(
    backgroundColor: primaryColor,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    padding: const EdgeInsets.symmetric(vertical: 16),
  );
}
