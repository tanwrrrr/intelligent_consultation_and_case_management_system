import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';

/// Mobile/Native implementation for saving downloaded files.
Future<String?> triggerFileDownload(
  List<int> bytes,
  String filename, {
  String mimeType = 'application/octet-stream',
}) async {
  if (kIsWeb) return null;

  // 1. On Android, attempt direct write to public Downloads directory first
  if (Platform.isAndroid) {
    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        String finalName = filename;
        File targetFile = File('${downloadDir.path}/$finalName');
        int counter = 1;
        while (await targetFile.exists()) {
          final dotIndex = filename.lastIndexOf('.');
          if (dotIndex != -1) {
            final namePart = filename.substring(0, dotIndex);
            final extPart = filename.substring(dotIndex);
            finalName = '${namePart}_$counter$extPart';
          } else {
            finalName = '${filename}_$counter';
          }
          targetFile = File('${downloadDir.path}/$finalName');
          counter++;
        }
        await targetFile.writeAsBytes(bytes);
        debugPrint('[DownloadHelper] Saved to Downloads folder: ${targetFile.path}');
        return targetFile.path;
      }
    } catch (e) {
      debugPrint('[DownloadHelper] Direct write to /storage/emulated/0/Download failed: $e');
    }
  }

  // 2. Fallback to FilePicker.saveFile (SAF system file saver)
  try {
    final uri = await FilePicker.saveFile(
      fileName: filename,
      bytes: Uint8List.fromList(bytes),
      mimeType: mimeType,
    );
    if (uri != null) {
      return uri.toString();
    }
  } catch (e) {
    debugPrint('[DownloadHelper] FilePicker.saveFile fallback failed: $e');
  }

  // 3. Fallback to system temp directory
  try {
    final tempDir = Directory.systemTemp;
    final tempFile = File('${tempDir.path}/$filename');
    await tempFile.writeAsBytes(bytes);
    return tempFile.path;
  } catch (_) {}

  return null;
}
