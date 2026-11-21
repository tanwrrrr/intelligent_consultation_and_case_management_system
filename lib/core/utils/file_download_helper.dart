/// Universal cross-platform file download helper.
/// Uses package:web on web platforms via conditional imports, and a safe stub on mobile/native platforms.
library;

export 'file_download_helper_stub.dart'
    if (dart.library.js_interop) 'file_download_helper_web.dart';
