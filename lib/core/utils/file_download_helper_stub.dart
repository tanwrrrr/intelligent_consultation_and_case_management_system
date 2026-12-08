import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';

const MethodChannel _filesChannel = MethodChannel('com.uniconsult/files');

/// Mobile/Native implementation for saving downloaded files.
Future<String?> triggerFileDownload(
  List<int> bytes,
  String filename, {
  String mimeType = 'application/octet-stream',
}) async {
  if (kIsWeb) return null;

  final u8Bytes = Uint8List.fromList(bytes);

  // 1. On Android, save natively via MediaStore.Downloads (API 29+) / public Downloads (API <=28)
  //    Works reliably across Android 8–15 without Scoped Storage Permission Denied errors.
  if (Platform.isAndroid) {
    try {
      final savedLocation = await _filesChannel.invokeMethod<String>(
        'saveFileToDownloads',
        {
          'bytes': u8Bytes,
          'fileName': filename,
          'mimeType': mimeType,
        },
      );
      if (savedLocation != null && savedLocation.isNotEmpty) {
        debugPrint('[DownloadHelper] Saved natively to: $savedLocation');
        return savedLocation;
      }
    } catch (e) {
      debugPrint('[DownloadHelper] Native Android MediaStore save failed: $e');
    }

    // Legacy fallback: direct write to public Downloads directory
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
        await targetFile.writeAsBytes(u8Bytes);
        debugPrint('[DownloadHelper] Saved to Downloads folder: ${targetFile.path}');
        return targetFile.path;
      }
    } catch (e) {
      debugPrint('[DownloadHelper] Direct write to /storage/emulated/0/Download failed: $e');
    }
  }

  // 2. Fallback to FilePicker.saveFile (SAF system file saver / desktop save dialog)
  try {
    final uri = await FilePicker.saveFile(
      fileName: filename,
      bytes: u8Bytes,
      mimeType: mimeType,
    );
    final savedStr = uri?.toString();
    if (savedStr != null && savedStr.isNotEmpty) {
      return savedStr;
    }
  } catch (e) {
    debugPrint('[DownloadHelper] FilePicker.saveFile fallback failed: $e');
  }

  // 3. Last-resort fallback to system temp directory
  try {
    final tempDir = Directory.systemTemp;
    final tempFile = File('${tempDir.path}/$filename');
    await tempFile.writeAsBytes(u8Bytes);
    return tempFile.path;
  } catch (_) {}

  return null;
}
