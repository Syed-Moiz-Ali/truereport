import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
void main() {
  test('sync applied result accepts backend assessment array and cached count', () {
    expect(SyncResult.fromJson({'applied': [{'itemCode': 'A'}, {'itemCode': 'B'}], 'conflicts': [], 'jobVersion': 2}).applied, 2);
    expect(SyncResult.fromJson({'applied': 2, 'conflicts': [], 'jobVersion': 2}).applied, 2);
  });
}
