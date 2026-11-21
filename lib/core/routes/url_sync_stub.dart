void syncBrowserUrl(String path) {
  // No-op on non-web platforms
}

String getCurrentBrowserPath() {
  return '/';
}

void setupBrowserPopStateListener(void Function(String path) onPathChanged) {
  // No-op on non-web platforms
}

