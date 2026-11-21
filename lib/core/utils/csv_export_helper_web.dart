import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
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

    // Trigger browser file download via Blob & Object URL (handles large files smoothly)
    final bytes = Uint8List.fromList(utf8.encode(csvString));
    final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'text/csv;charset=utf-8'));
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = filename.endsWith('.csv') ? filename : '$filename.csv'
      ..style.display = 'none';

    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
  }

  static String _escapeCsvCell(String cell) {
    if (cell.contains(',') || cell.contains('"') || cell.contains('\n')) {
      return '"${cell.replaceAll('"', '""')}"';
    }
    return cell;
  }
}
