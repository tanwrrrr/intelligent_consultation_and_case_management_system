import 'url_sync_stub.dart'
    if (dart.library.js_interop) 'url_sync_web.dart' as impl;

void syncBrowserUrl(String path) => impl.syncBrowserUrl(path);

String getCurrentBrowserPath() => impl.getCurrentBrowserPath();

void setupBrowserPopStateListener(void Function(String path) onPathChanged) =>
    impl.setupBrowserPopStateListener(onPathChanged);

