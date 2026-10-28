import 'dart:convert';
import 'package:web/web.dart' as web;

/// Web implementation of CsvExportHelper using package:web.
class CsvExportHelper {
  static void exportCsv({
    required String filename,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) {
    final StringBuffer csvBuffer = StringBuffer();

    // 1. Write Header Row
    csvBuffer.writeln(headers.map((h) => _escapeCsvCell(h)).join(','));

    // 2. Write Data Rows
    for (final row in rows) {
      csvBuffer.writeln(row.map((cell) => _escapeCsvCell(cell?.toString() ?? '')).join(','));
    }

    final csvString = csvBuffer.toString();

    // Trigger browser file download via Data URI
    final encoded = base64Encode(utf8.encode(csvString));
    final dataUri = 'data:text/csv;charset=utf-8;base64,$encoded';
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = dataUri
      ..download = filename.endsWith('.csv') ? filename : '$filename.csv'
      ..style.display = 'none';

    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
  }

  static String _escapeCsvCell(String cell) {
    if (cell.contains(',') || cell.contains('"') || cell.contains('\n')) {
      return '"${cell.replaceAll('"', '""')}"';
    }
    return cell;
  }
}
