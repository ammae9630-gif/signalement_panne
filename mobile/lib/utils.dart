import 'package:flutter/material.dart';

Color statutColor(String s) {
  switch (s) {
    case 'ouvert':
      return Colors.red.shade400;
    case 'en_cours':
      return Colors.orange.shade600;
    case 'resolu':
      return Colors.teal.shade500;
    default:
      return Colors.blueGrey;
  }
}

Color prioriteColor(String p) {
  switch (p) {
    case 'haute':
      return Colors.red.shade400;
    case 'basse':
      return Colors.green.shade500;
    default:
      return Colors.amber.shade700;
  }
}

/// « 2026-11-18 06:03:00 » -> « 18/11/2026 06:03 »
String formatDateTime(String s) {
  if (s.length < 16) return s;
  return '${s.substring(8, 10)}/${s.substring(5, 7)}/${s.substring(0, 4)} ${s.substring(11, 16)}';
}

/// « 2026-11-18 » -> « 18/11/2026 »
String formatDay(String s) {
  if (s.length < 10) return s;
  return '${s.substring(8, 10)}/${s.substring(5, 7)}/${s.substring(0, 4)}';
}

/// Date -> « 2026-11-18 » (format attendu par l'API)
String apiDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Boîte rouge d'erreur sous un formulaire.
Widget errorBox(String message) => Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
      child: Text(message, style: TextStyle(color: Colors.red.shade900)),
    );
