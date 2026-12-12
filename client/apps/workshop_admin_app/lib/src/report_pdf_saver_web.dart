import 'dart:convert';

import 'package:web/web.dart' as web;

Future<String> saveReportPdf(List<int> bytes) async {
  final anchor = web.HTMLAnchorElement()
    ..href = 'data:application/pdf;base64,${base64Encode(bytes)}'
    ..download = 'inspection-report.pdf';
  anchor.click();
  return 'inspection-report.pdf';
}

Future<String> saveReviewMedia(
  List<int> bytes,
  String filename,
  String mime,
) async {
  final anchor = web.HTMLAnchorElement()
    ..href =
        'data:$mime;base64,${base64Encode(bytes)}' // gate-allow: literal - data URI MIME prefix, not copy.
    ..download = filename;
  anchor.click();
  return filename;
}
