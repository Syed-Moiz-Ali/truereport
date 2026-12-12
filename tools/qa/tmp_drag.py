p = "client/apps/technician_app/test/inspection/assessment_screen_test.dart"
s = open(p, encoding="utf-8").read()
old = """      await tester.tap(find.widgetWithText(AppFilterChip, 'Major'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AppFilterChip>(find.widgetWithText(AppFilterChip, 'Major'))
            .selected,
        isTrue,
      );
      await tester.tap(find.text('Save & finish'));
      await tester.pumpAndSettle();"""
new = """      await tester.tap(find.widgetWithText(AppFilterChip, 'Major'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AppFilterChip>(find.widgetWithText(AppFilterChip, 'Major'))
            .selected,
        isTrue,
      );
      await tester.dragUntilVisible(
        find.text('Save & finish'),
        find.byType(Scrollable).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save & finish'));
      await tester.pumpAndSettle();"""
assert s.count(old) == 1
open(p, "w", encoding="utf-8").write(s.replace(old, new))
print("ok")
