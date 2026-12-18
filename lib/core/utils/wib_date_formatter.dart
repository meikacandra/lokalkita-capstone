/// Konverter timestamp ISO-8601 UTC dari server ke tampilan WIB (UTC+7).
///
/// Menggunakan offset eksplisit UTC+7 agar tidak bergantung pada zona waktu
/// lokal perangkat pengguna.
abstract final class WibDateFormatter {
  static const List<String> _indonesianShortMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  /// Mengonversi `DateTime` (atau ISO-8601 string) ke format `7 Des 2026, 08:00 WIB`.
  static String formatFromDateTime(DateTime dateTime) {
    final wib = dateTime.toUtc().add(const Duration(hours: 7));
    final day = wib.day;
    final month = _indonesianShortMonths[wib.month - 1];
    final year = wib.year;
    final hour = wib.hour.toString().padLeft(2, '0');
    final minute = wib.minute.toString().padLeft(2, '0');
    return '$day $month $year, $hour:$minute WIB';
  }

  static String formatFromIso(String? isoString, {String fallback = '-'}) {
    if (isoString == null || isoString.trim().isEmpty) {
      return fallback;
    }
    final parsed = DateTime.tryParse(isoString.trim());
    if (parsed == null) {
      return fallback;
    }
    return formatFromDateTime(parsed);
  }
}
