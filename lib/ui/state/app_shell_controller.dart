typedef AppShellCallback = void Function();

AppShellCallback? _openAppShellSettingsPanel;
AppShellCallback? _closeAppShellSettingsPanel;

void registerAppShellCallbacks({
  required AppShellCallback open,
  required AppShellCallback close,
}) {
  _openAppShellSettingsPanel = open;
  _closeAppShellSettingsPanel = close;
}

void unregisterAppShellCallbacks({
  AppShellCallback? open,
  AppShellCallback? close,
}) {
  if (open != null && identical(_openAppShellSettingsPanel, open)) {
    _openAppShellSettingsPanel = null;
  }
  if (close != null && identical(_closeAppShellSettingsPanel, close)) {
    _closeAppShellSettingsPanel = null;
  }
}

void openAppShellSettingsPanel() {
  _openAppShellSettingsPanel?.call();
}

void closeAppShellSettingsPanel() {
  _closeAppShellSettingsPanel?.call();
}
