import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Formats et calculs de dates partagés par les écrans.
abstract final class Dates {
  static const weekdays = [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];

  /// 1 = lundi … 7 = dimanche (comme isodow côté PostgreSQL).
  static String weekdayLabel(int dayOfWeek) {
    if (dayOfWeek < 1 || dayOfWeek > 7) return '?';
    return weekdays[dayOfWeek - 1];
  }

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime startOfWeek(DateTime value) {
    final day = dateOnly(value);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Format SQL d'une date : 2026-11-15.
  static String sql(DateTime value) => DateFormat('yyyy-MM-dd').format(value);

  static DateTime parseDate(String raw) => DateTime.parse(raw);

  static DateTime? tryParseDateTime(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  /// "08:30:00" → "08:30".
  static String shortTime(String raw) {
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }

  static String sqlTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  static TimeOfDay parseTime(String raw) {
    final parts = raw.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts.first) ?? 0,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
  }

  static String day(DateTime value) =>
      DateFormat('EEEE d MMMM', 'fr_FR').format(value);

  static String shortDay(DateTime value) =>
      DateFormat('EEE d MMM', 'fr_FR').format(value);

  static String date(DateTime value) =>
      DateFormat('dd/MM/yyyy').format(value);

  static String dateTime(DateTime value) =>
      DateFormat('dd/MM/yyyy HH:mm').format(value.toLocal());

  /// Année scolaire qui contient [value] : septembre → août.
  static String academicYear([DateTime? value]) {
    final now = value ?? DateTime.now();
    final start = now.month >= 8 ? now.year : now.year - 1;
    return '$start-${start + 1}';
  }
}

/// "#1F4B99" → Color. Retombe sur la couleur du thème si la valeur est invalide.
Color colorFromHex(String? hex, {Color fallback = const Color(0xFF1F4B99)}) {
  final value = (hex ?? '').replaceFirst('#', '');
  if (value.length != 6) return fallback;
  final parsed = int.tryParse(value, radix: 16);
  if (parsed == null) return fallback;
  return Color(0xFF000000 | parsed);
}
