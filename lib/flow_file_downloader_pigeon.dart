import 'package:flutter/foundation.dart';

import 'flow_file_downloader_platform_interface.dart';
import 'src/messages.g.dart';

/// An implementation of [FlowFileDownloaderPlatform] that uses Pigeon, for
/// non-web platforms.
class PigeonFlowFileDownloader extends FlowFileDownloaderPlatform {
  /// Creates a new plugin implementation instance.
  PigeonFlowFileDownloader({
    @visibleForTesting FlowFileDownloaderPluginApi? api,
  }) : _hostApi = api ?? FlowFileDownloaderPluginApi();

  final FlowFileDownloaderPluginApi _hostApi;

  @override
  Future<String?> getPlatformVersion() async {
    return _hostApi.getPlatformVersion();
  }
}
