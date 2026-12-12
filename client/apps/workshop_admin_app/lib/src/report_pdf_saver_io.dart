import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> saveReportPdf(List<int> bytes) async {
  final directory = await getApplicationDocumentsDirectory();
  final file = File('${directory.path}/inspection-report.pdf');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

Future<String> saveReviewMedia(
  List<int> bytes,
  String filename,
  String mime,
) async {
  final directory = await getApplicationDocumentsDirectory();
  final file = File('${directory.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
