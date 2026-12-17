import 'dart:io';

void downloadBytes(
  String filename,
  List<int> bytes, {
  String mimeType = 'application/json',
}) {
  File(filename).writeAsBytesSync(bytes);
}
