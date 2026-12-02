p = "client/apps/technician_app/test/inspection/assessment_screen_test.dart"
s = open(p, encoding="utf-8").read()
old = """      final evidence = [
        _evidence(type: 'PHOTO'),
      ];
      await tester.pumpWidget(
        _scope(
          child: _host(_page(checklist)),
          checklist: checklist,
          evidence: evidence,
          extra: [technicianApiProvider.overrideWith((ref) => api)],
        ),
      );
      await tester.pumpAndSettle();

      Future<void> tapVisible(String label) async {"""
new = """      final evidence = [
        _evidence(type: 'PHOTO'),
        _evidence(type: 'VIDEO', id: 'ev-2'),
      ];
      await tester.pumpWidget(
        _scope(
          child: _host(_page(checklist)),
          checklist: checklist,
          evidence: evidence,
          extra: [technicianApiProvider.overrideWith((ref) => api)],
        ),
      );
      await tester.pumpAndSettle();

      Future<void> tapVisible(String label) async {"""
assert s.count(old) == 1
s = s.replace(old, new)
old2 = """      debugPrint('SV2-AFTER: ' + allTexts.join(' | '));
      debugPrint('SV2-SAVED: ${api.saved.length}');
      expect(api.saved, isNotEmpty);"""
new2 = """      expect(api.saved, isNotEmpty);"""
# remove the debug dump lines entirely
import re

s = re.sub(r"\n      final allTexts = .*?\n", "\n", s)
assert s.count(old2) == 1
s = s.replace(old2, new2)
open(p, "w", encoding="utf-8").write(s)
print("ok")
