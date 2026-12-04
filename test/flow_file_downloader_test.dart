import "package:flow_file_downloader/flow_file_downloader.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test('FlowFileDownloader exposes download API', () {
    expect(FlowFileDownloader.download, isA());
    expect(FlowFileDownloader.pause, isA());
    expect(FlowFileDownloader.resume, isA());
    expect(FlowFileDownloader.cancel, isA());
    expect(FlowFileDownloader.cancelAll, isA());
    expect(FlowFileDownloader.retry, isA());
  });

  test('FlowDownloadTask progress calculation', () {
    final task = FlowDownloadTask(
      id: '1',
      fileName: 'test.mp4',
      url: 'https://example.com/test.mp4',
      downloadedBytes: 50,
      totalBytes: 100,
      createdAt: DateTime.now(),
    );

    expect(task.progress, 0.5);
  });
}
