// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'flow_download_task.dart';
import 'flow_downloader_controller.dart';

typedef FlowDownloaderWidgetBuilder = Widget Function(
  BuildContext context,
  List<FlowDownloadTask> downloads,
  FlowDownloaderController controller,
);

class FlowDownloaderBuilder extends StatefulWidget {
  final FlowDownloaderWidgetBuilder builder;

  const FlowDownloaderBuilder({
    super.key,
    required this.builder,
  });

  @override
  State<FlowDownloaderBuilder> createState() =>
      _FlowDownloaderBuilderState();
}

class _FlowDownloaderBuilderState extends State<FlowDownloaderBuilder> {
  final FlowDownloaderController _controller =
      FlowDownloaderController.instance;

  @override
  void initState() {
    super.initState();
    _controller.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FlowDownloadTask>>(
      stream: _controller.stream,
      initialData: _controller.downloads,
      builder: (context, snapshot) {
        return widget.builder(
          context,
          snapshot.data ?? [],
          _controller,
        );
      },
    );
  }
}