import 'dart:js_interop';
import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Web implementation of triggerFileDownload using browser anchor element & Blob URL.
Future<String?> triggerFileDownload(
  List<int> bytes,
  String filename, {
  String mimeType = 'application/octet-stream',
}) async {
  try {
    final u8List = Uint8List.fromList(bytes);
    final blob = web.Blob([u8List.toJS].toJS, web.BlobPropertyBag(type: mimeType));
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = filename
      ..style.display = 'none';
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
    return filename;
  } catch (e) {
    debugPrint('[Web Download Error] $e');
    return null;
  }
}
