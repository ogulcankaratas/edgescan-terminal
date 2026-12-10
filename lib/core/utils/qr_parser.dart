/// Existing cylinder QR codes can be plain serial numbers (`OX-2025-00101`)
/// or full URLs (`https://gaz.firma.com/t/OX-2025-00102` or
/// `https://qr.endustrigaz.tr/id=CO2-40-00301`).
///
/// The raw QR text (`rawQrValue`) is ALWAYS preserved verbatim as the unique
/// identifier in local storage and PostgreSQL. This helper only derives a
/// human-friendly short label for compact list cards.
class QrParser {
  QrParser._();

  static String normalizeRaw(String input) => input.trim();

  static String extractDisplaySerial(String rawQrValue) {
    final trimmed = rawQrValue.trim();
    if (trimmed.isEmpty) return '-';

    final uri = Uri.tryParse(trimmed);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      for (final key in ['serial', 'code', 'id', 'sn', 'qr', 't']) {
        final v = uri.queryParameters[key];
        if (v != null && v.trim().isNotEmpty) {
          return v.trim();
        }
      }
      final nonEmptySegments =
          uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
      if (nonEmptySegments.isNotEmpty) {
        final last = nonEmptySegments.last.trim();
        if (last.contains('=')) {
          return last.split('=').last.trim();
        }
        return last;
      }
    }
    return trimmed;
  }

  static bool isUrl(String rawQrValue) {
    final uri = Uri.tryParse(rawQrValue.trim());
    return uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
  }
}
