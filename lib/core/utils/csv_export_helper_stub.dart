/// Native/Mobile stub implementation for CsvExportHelper.
///
/// Because analytics export is an Admin Web-only feature, this stub
/// provides the exact same API signature so Android and iOS can compile
/// cleanly without importing Web-only APIs.
class CsvExportHelper {
  static void exportCsv({
    required String filename,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) {
    throw UnsupportedError('Report export is available on Admin Web only.');
  }
}
