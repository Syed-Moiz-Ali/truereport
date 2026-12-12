Future<String> saveReportPdf(List<int> bytes) {
  throw UnsupportedError('PDF download is not supported on this platform');
}

Future<String> saveReviewMedia(List<int> bytes, String filename, String mime) =>
    Future.error(
      UnsupportedError('Media downloads are unavailable on this platform'), // gate-allow: literal - error discarded by caller (localized generic failure shown); never rendered.
    );
