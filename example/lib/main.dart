// ignore_for_file: deprecated_member_use, unnecessary_underscores

import 'package:flutter/material.dart';
import 'package:flow_file_downloader/flow_file_downloader.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Flow File Downloader',
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
      ),
      home: const DownloadScreen(),
    );
  }
}

class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key});
  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  final TextEditingController urlController = TextEditingController();
  final TextEditingController fileNameController = TextEditingController();

  Future<void> startDownload() async {
    final url = urlController.text.trim();
    final fileName = fileNameController.text.trim();

    if (url.isEmpty || fileName.isEmpty) {
      showMessage('Please enter URL and file name');
      return;
    }

    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      showMessage('Please enter a valid HTTP or HTTPS URL');
      return;
    }

    if (fileName.contains('/') ||
        fileName.contains('\\') ||
        fileName == '.' ||
        fileName == '..') {
      showMessage('Please enter a valid file name');
      return;
    }

    try {
      final taskId = await FlowFileDownloader.download(
        fileName,
        url,
        // directory: '/storage/emulated/0/Download'
      );
      showMessage('Download added: $fileName');
      debugPrint('Download task ID: $taskId');
    } catch (e) {
      showMessage('Download failed to start: $e');
    }
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String statusText(FlowDownloadStatus status) {
    switch (status) {
      case FlowDownloadStatus.queued:
        return 'Queued';
      case FlowDownloadStatus.downloading:
        return 'Downloading';
      case FlowDownloadStatus.paused:
        return 'Paused';
      case FlowDownloadStatus.completed:
        return 'Completed';
      case FlowDownloadStatus.failed:
        return 'Failed';
      case FlowDownloadStatus.cancelled:
        return 'Cancelled';
    }
  }

  @override
  void dispose() {
    urlController.dispose();
    fileNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flow File Downloader'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: urlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                hintText: 'Paste file download URL',
                labelText: 'Download URL',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: fileNameController,
              decoration: const InputDecoration(
                hintText: 'sample.mp4',
                labelText: 'File Name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.insert_drive_file),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: startDownload,
                icon: const Icon(Icons.download),
                label: const Text('Download'),
              ),
            ),
            const SizedBox(height: 20),
            const Divider(),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Download Tasks',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FlowDownloaderBuilder(
                builder: (context, downloads, controller) {
                  if (downloads.isEmpty) {
                    return const Center(
                      child: Text('No downloads yet'),
                    );
                  }
                  return ListView.separated(
                    itemCount: downloads.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final task = downloads[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                task.fileName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(statusText(task.status)),
                                  Text(
                                    '${(task.progress * 100).toStringAsFixed(1)}%',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: task.progress,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${formatBytes(task.downloadedBytes)}'
                                ' / ${formatBytes(task.totalBytes)}',
                              ),
                              if (task.error != null)
                                Text(
                                  task.error!,
                                  style: const TextStyle(
                                    color: Colors.red,
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (task.status ==
                                      FlowDownloadStatus.downloading)
                                    IconButton(
                                      onPressed: () =>
                                          controller.pause(task.id),
                                      icon: const Icon(Icons.pause),
                                    ),
                                  if (task.status ==
                                      FlowDownloadStatus.paused)
                                    IconButton(
                                      onPressed: () =>
                                          controller.resume(task.id),
                                      icon: const Icon(Icons.play_arrow),
                                    ),
                                  if (task.status ==
                                          FlowDownloadStatus.downloading ||
                                      task.status ==
                                          FlowDownloadStatus.queued ||
                                      task.status ==
                                          FlowDownloadStatus.paused)
                                    IconButton(
                                      onPressed: () =>
                                          controller.cancel(task.id),
                                      icon: const Icon(Icons.cancel),
                                    ),
                                  if (task.status ==
                                          FlowDownloadStatus.failed ||
                                      task.status ==
                                          FlowDownloadStatus.cancelled)
                                    IconButton(
                                      onPressed: () =>
                                          controller.retry(task.id),
                                      icon: const Icon(Icons.refresh),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}