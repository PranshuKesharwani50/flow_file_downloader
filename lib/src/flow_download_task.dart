import 'flow_download_status.dart';

class FlowDownloadTask {
  final String id;
  final String fileName;
  final String url;
  final String? filePath;
  final int downloadedBytes;
  final int totalBytes;
  final double speed;
  final Duration? remainingTime;
  final FlowDownloadStatus status;
  final String? error;
  final DateTime createdAt;

  const FlowDownloadTask({
    required this.id,
    required this.fileName,
    required this.url,
    this.filePath,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.speed = 0,
    this.remainingTime,
    this.status = FlowDownloadStatus.queued,
    this.error,
    required this.createdAt,
  });

  double get progress {
    if (totalBytes <= 0) return 0;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  bool get isCompleted => status == FlowDownloadStatus.completed;
  bool get isDownloading => status == FlowDownloadStatus.downloading;
  bool get isPaused => status == FlowDownloadStatus.paused;
  bool get isFailed => status == FlowDownloadStatus.failed;

  factory FlowDownloadTask.fromMap(Map<dynamic, dynamic> map) {
    return FlowDownloadTask(
      id: map['id']?.toString() ?? '',
      fileName: map['fileName']?.toString() ?? '',
      url: map['url']?.toString() ?? '',
      filePath: map['filePath']?.toString(),
      downloadedBytes: (map['downloadedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: (map['totalBytes'] as num?)?.toInt() ?? 0,
      speed: (map['speed'] as num?)?.toDouble() ?? 0,
      remainingTime: map['remainingTime'] != null
          ? Duration(seconds: (map['remainingTime'] as num).toInt())
          : null,
      status: FlowDownloadStatus.values.firstWhere(
        (value) => value.name == map['status'],
        orElse: () => FlowDownloadStatus.queued,
      ),
      error: map['error']?.toString(),
      createdAt:
          DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fileName': fileName,
      'url': url,
      'filePath': filePath,
      'downloadedBytes': downloadedBytes,
      'totalBytes': totalBytes,
      'speed': speed,
      'remainingTime': remainingTime?.inSeconds,
      'status': status.name,
      'error': error,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  FlowDownloadTask copyWith({
    String? filePath,
    int? downloadedBytes,
    int? totalBytes,
    double? speed,
    Duration? remainingTime,
    FlowDownloadStatus? status,
    String? error,
  }) {
    return FlowDownloadTask(
      id: id,
      fileName: fileName,
      url: url,
      filePath: filePath ?? this.filePath,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      speed: speed ?? this.speed,
      remainingTime: remainingTime ?? this.remainingTime,
      status: status ?? this.status,
      error: error,
      createdAt: createdAt,
    );
  }
}
