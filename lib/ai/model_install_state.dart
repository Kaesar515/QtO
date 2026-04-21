abstract final class AiModelInstallState {
  static const notDownloaded = 'not_downloaded';
  static const downloading = 'downloading';
  static const downloaded = 'downloaded';
  static const verifying = 'verifying';
  static const ready = 'ready';
  static const failed = 'failed';
  static const updateAvailable = 'update_available';

  static bool isReady(String state) => state == ready || state == 'installed';

  static bool isBusy(String state) =>
      state == downloading || state == verifying || state == 'installing';
}
