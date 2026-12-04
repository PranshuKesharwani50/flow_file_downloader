class FlowDownloadRequest {
  final String fileName;
  final String url;
  final String? directory;
  final Map<String, String>? headers;
  final bool overwrite;

  const FlowDownloadRequest({
    required this.fileName,
    required this.url,
    this.directory,
    this.headers,
    this.overwrite = false,
  });
}
