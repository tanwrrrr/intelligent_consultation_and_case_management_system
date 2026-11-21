import 'dart:js_interop';
import 'package:web/web.dart' as web;

void syncBrowserUrl(String path) {
  try {
    final current = web.window.location.pathname;
    if (current != path) {
      web.window.history.pushState(null, '', path);
    }
  } catch (_) {}
}

String getCurrentBrowserPath() {
  try {
    return web.window.location.pathname;
  } catch (_) {
    return '/';
  }
}

void setupBrowserPopStateListener(void Function(String path) onPathChanged) {
  try {
    web.window.onpopstate = ((web.Event _) {
      final current = web.window.location.pathname;
      onPathChanged(current);
    }).toJS;
  } catch (_) {}
}

