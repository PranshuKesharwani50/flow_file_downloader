import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'flow_file_downloader_pigeon.dart';

abstract class FlowFileDownloaderPlatform extends PlatformInterface {
  /// Constructs a FlowFileDownloaderPlatform.
  FlowFileDownloaderPlatform() : super(token: _token);

  static final Object _token = Object();

  static FlowFileDownloaderPlatform _instance = PigeonFlowFileDownloader();

  /// The instance of [FlowFileDownloaderPlatform] to use.
  ///
  /// Defaults to [PigeonFlowFileDownloader].
  static FlowFileDownloaderPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [FlowFileDownloaderPlatform] when
  /// they register themselves.
  static set instance(FlowFileDownloaderPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
