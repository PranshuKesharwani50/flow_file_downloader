import 'src/flow_download_task.dart';
import 'src/flow_downloader_controller.dart';

export 'src/flow_download_task.dart';
export 'src/flow_download_status.dart';
export 'src/flow_downloader_builder.dart';

class FlowFileDownloader {
  FlowFileDownloader._();

  static final FlowDownloaderController _controller =
      FlowDownloaderController.instance;

  static Future<void> initialize() {
    return _controller.initialize();
  }

  static Future<String> download(
    String fileName,
    String url, {
    String? directory,
    Map<String, String>? headers,
    bool overwrite = false,
  }) {
    return _controller.download(
      fileName,
      url,
      directory: directory,
      headers: headers,
      overwrite: overwrite,
    );
  }

  static Future<void> pause(String taskId) {
    return _controller.pause(taskId);
  }

  static Future<void> resume(String taskId) {
    return _controller.resume(taskId);
  }

  static Future<void> cancel(String taskId) {
    return _controller.cancel(taskId);
  }

  static Future<void> cancelAll() {
    return _controller.cancelAll();
  }

  static Future<void> retry(String taskId) {
    return _controller.retry(taskId);
  }

  static List<FlowDownloadTask> get downloads {
    return _controller.downloads;
  }
}
