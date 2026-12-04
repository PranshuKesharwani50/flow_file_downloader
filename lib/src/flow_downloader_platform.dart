import 'package:flutter/services.dart';
import 'flow_download_task.dart';

class FlowDownloaderPlatform {
  static const MethodChannel _methodChannel = MethodChannel(
    'flow_file_downloader/methods',
  );

  static const EventChannel _eventChannel = EventChannel(
    'flow_file_downloader/events',
  );

  static Stream<Map<dynamic, dynamic>> get events {
    return _eventChannel.receiveBroadcastStream().map(
      (event) => Map<dynamic, dynamic>.from(event as Map),
    );
  }

  static Future<void> initialize() async {
    await _methodChannel.invokeMethod('initialize');
  }

  static Future<void> download({
    required String id,
    required String fileName,
    required String url,
    String? directory,
    Map<String, String>? headers,
    bool overwrite = false,
  }) async {
    await _methodChannel.invokeMethod('download', {
      'id': id,
      'fileName': fileName,
      'url': url,
      'directory': directory,
      'headers': headers,
      'overwrite': overwrite,
    });
  }

  static Future<void> pause(String taskId) async {
    await _methodChannel.invokeMethod('pause', {
      'taskId': taskId,
    });
  }

  static Future<void> resume(String taskId) async {
    await _methodChannel.invokeMethod('resume', {
      'taskId': taskId,
    });
  }

  static Future<void> cancel(String taskId) async {
    await _methodChannel.invokeMethod('cancel', {
      'taskId': taskId,
    });
  }

  static Future<void> cancelAll() async {
    await _methodChannel.invokeMethod('cancelAll');
  }

  static Future<void> retry(String taskId) async {
    await _methodChannel.invokeMethod('retry', {
      'taskId': taskId,
    });
  }

  static Future<List<FlowDownloadTask>> getDownloads() async {
    final result = await _methodChannel.invokeMethod('getDownloads');

    if (result == null) return [];

    return (result as List)
        .map((item) => FlowDownloadTask.fromMap(
              Map<dynamic, dynamic>.from(item as Map),
            ))
        .toList();
  }
}