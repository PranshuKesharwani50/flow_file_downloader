import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flow_file_downloader/flow_file_downloader.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('FlowFileDownloader initialization test', (tester) async {
    await FlowFileDownloader.initialize();
    expect(FlowFileDownloader.downloads, isA<List>());
  });
}
