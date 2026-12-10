import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static final DateFormat _dateTime = DateFormat('dd.MM.yyyy HH:mm');
  static final DateFormat _timeOnly = DateFormat('HH:mm');
  static final DateFormat _dateOnly = DateFormat('dd.MM.yyyy');

  static String formatDateTime(DateTime dt) => _dateTime.format(dt.toLocal());

  static String formatTime(DateTime dt) => _timeOnly.format(dt.toLocal());

  static String formatDate(DateTime dt) => _dateOnly.format(dt.toLocal());

  static String formatRelative(DateTime dt) {
    final local = dt.toLocal();
    final diff = DateTime.now().difference(local);

    if (diff.inSeconds < 45) return 'Az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24 && _isSameDay(local, DateTime.now())) {
      return 'Bugün ${_timeOnly.format(local)}';
    }
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    if (_isSameDay(local, yesterday)) {
      return 'Dün ${_timeOnly.format(local)}';
    }
    return _dateTime.format(local);
  }

  static bool isToday(DateTime dt) => _isSameDay(dt.toLocal(), DateTime.now());

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
