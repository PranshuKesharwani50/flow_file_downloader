import 'dart:async';
import 'package:flow_file_downloader/src/flow_download_status.dart';
import 'package:flow_file_downloader/src/flow_download_task.dart';
import 'package:flow_file_downloader/src/flow_downloader_platform.dart';

class FlowDownloaderController {
  FlowDownloaderController._();

  static final FlowDownloaderController instance = FlowDownloaderController._();

  static const Duration completedRemovalDelay = Duration(seconds: 1);

  final Map<String, FlowDownloadTask> _downloads = {};
  final Map<String, Timer> _completedRemovalTimers = {};

  final StreamController<List<FlowDownloadTask>> _controller =
      StreamController<List<FlowDownloadTask>>.broadcast();

  StreamSubscription<Map<dynamic, dynamic>>? _eventSubscription;

  int _idCounter = 0;
  bool _initialized = false;
  bool _disposed = false;

  List<FlowDownloadTask> get downloads =>
      List.unmodifiable(_downloads.values.toList());

  Stream<List<FlowDownloadTask>> get stream => _controller.stream;

  Future<void> initialize() async {
    if (_initialized || _disposed) return;

    _eventSubscription = FlowDownloaderPlatform.events.listen(
      _handleEvent,
    );

    try {
      final initialDownloads = await FlowDownloaderPlatform.getDownloads();

      for (final task in initialDownloads) {
        _updateTask(task.id, task);
      }

      _initialized = true;
      _notify();
    } catch (e) {
      await _eventSubscription?.cancel();
      _eventSubscription = null;
      rethrow;
    }
  }

  String _generateId() {
    _idCounter++;
    return '${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  Future<String> download(
    String fileName,
    String url, {
    String? directory,
    Map<String, String>? headers,
    bool overwrite = false,
  }) async {
    await initialize();

    final id = _generateId();

    final task = FlowDownloadTask(
      id: id,
      fileName: fileName,
      url: url,
      createdAt: DateTime.now(),
    );

    _updateTask(id, task);

    try {
      await FlowDownloaderPlatform.download(
        id: id,
        fileName: fileName,
        url: url,
        directory: directory,
        headers: headers,
        overwrite: overwrite,
      );
    } catch (e) {
      _updateTask(
        id,
        task.copyWith(
          status: FlowDownloadStatus.failed,
          error: e.toString(),
        ),
      );
      rethrow;
    }

    return id;
  }

  Future<void> pause(String taskId) async {
    await FlowDownloaderPlatform.pause(taskId);
  }

  Future<void> resume(String taskId) async {
    await FlowDownloaderPlatform.resume(taskId);
  }

  Future<void> cancel(String taskId) async {
    _cancelCompletedRemoval(taskId);
    await FlowDownloaderPlatform.cancel(taskId);
  }

  Future<void> cancelAll() async {
    for (final timer in _completedRemovalTimers.values) {
      timer.cancel();
    }

    _completedRemovalTimers.clear();

    await FlowDownloaderPlatform.cancelAll();
  }

  Future<void> retry(String taskId) async {
    _cancelCompletedRemoval(taskId);
    await FlowDownloaderPlatform.retry(taskId);
  }

  // Manually remove a task from the active list.
  // This does not delete the downloaded file.
  void removeTask(String taskId) {
    _cancelCompletedRemoval(taskId);

    if (_downloads.remove(taskId) != null) {
      _notify();
    }
  }

  void _handleEvent(Map<dynamic, dynamic> event) {
    if (_disposed) return;

    final taskData = event['task'];

    if (taskData == null) return;

    final task = FlowDownloadTask.fromMap(
      Map<dynamic, dynamic>.from(taskData as Map),
    );

    _updateTask(task.id, task);
  }

  void _updateTask(String id, FlowDownloadTask task) {
    if (_disposed) return;

    _downloads[id] = task;

    if (task.status == FlowDownloadStatus.completed) {
      _scheduleCompletedRemoval(id);
    } else {
      _cancelCompletedRemoval(id);
    }

    _notify();
  }

  void _scheduleCompletedRemoval(String id) {
    _cancelCompletedRemoval(id);

    _completedRemovalTimers[id] = Timer(
      completedRemovalDelay,
      () {
        if (_disposed) return;

        final currentTask = _downloads[id];

        if (currentTask?.status == FlowDownloadStatus.completed) {
          _downloads.remove(id);
          _completedRemovalTimers.remove(id);
          _notify();
        }
      },
    );
  }

  void _cancelCompletedRemoval(String id) {
    _completedRemovalTimers.remove(id)?.cancel();
  }

  void _notify() {
    if (!_controller.isClosed && !_disposed) {
      _controller.add(downloads);
    }
  }

  void dispose() {
    if (_disposed) return;

    _disposed = true;
    _initialized = false;

    _eventSubscription?.cancel();
    _eventSubscription = null;

    for (final timer in _completedRemovalTimers.values) {
      timer.cancel();
    }

    _completedRemovalTimers.clear();
    _downloads.clear();

    _controller.close();
  }
}