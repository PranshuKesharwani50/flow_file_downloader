import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_file_downloader/flow_file_downloader_pigeon.dart';
import 'package:flow_file_downloader/src/messages.g.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('getPlatformVersion', () async {
    final api = FakeFlowFileDownloaderPluginApi(platformVersion: '42');
    final plugin = PigeonFlowFileDownloader(api: api);

    expect(await plugin.getPlatformVersion(), '42');
  });
}

/// Fake implementation of the Pigeon API that provides a pre-set response.
class FakeFlowFileDownloaderPluginApi implements FlowFileDownloaderPluginApi {
  FakeFlowFileDownloaderPluginApi({required this.platformVersion});

  final String platformVersion;

  @override
  Future<String> getPlatformVersion() async {
    return platformVersion;
  }

  @override
  // ignore: non_constant_identifier_names
  BinaryMessenger? get pigeonVar_binaryMessenger => null;

  @override
  // ignore: non_constant_identifier_names
  String get pigeonVar_messageChannelSuffix => '';
}
