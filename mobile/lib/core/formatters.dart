import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static String hariTanggal(DateTime date) {
    return DateFormat('EEEE, d MMMM', 'id_ID').format(date);
  }

  static String tanggalPendek(DateTime date) {
    return DateFormat('EEE d MMM', 'id_ID').format(date);
  }

  static String? rentangTanggal(DateTime? berangkat, DateTime? pulang) {
    if (berangkat == null) return null;
    final start = tanggalPendek(berangkat);
    if (pulang == null) return start;
    return '$start – ${tanggalPendek(pulang)}';
  }

  static String countdownBerangkat(DateTime? berangkat) {
    if (berangkat == null) return 'Jadwal fleksibel';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(berangkat.year, berangkat.month, berangkat.day);
    final diff = target.difference(today).inDays;
    if (diff < 0) return 'Sudah berangkat';
    if (diff == 0) return 'Berangkat hari ini!';
    if (diff == 1) return 'Berangkat besok';
    return 'Berangkat $diff hari lagi';
  }

  static String toApiDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String inisial(String nama) {
    final trimmed = nama.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.length == 1) {
      final v = parts.first;
      return (v.length == 1 ? v : v.substring(0, 2)).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }
}
