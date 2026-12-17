import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/auth/workshop_login_page.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

/// Contrast-safe sample brand (blue action, amber highlight): the workshop
/// sign-in reads its action colour from the ws tokens, so a branded theme
/// must repaint the submit button and the mark without touching layout.
const OrgBrand _brand = OrgBrand(
  brandName: 'Al Rashid Motors',
  primary: Color(0xFF1D4ED8),
  accent: Color(0xFFB45309),
);

void main() {
  testWidgets('signin_390_branded', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      size: const Size(390, 844),
      overrides: workshopOverrides(signedOut: true),
      theme: wsTheme(brand: _brand),
      child: const WorkshopLoginPage(),
    );
    final context = tester.element(find.byType(WorkshopLoginPage));
    expect(
      Theme.of(context).extension<WorkshopTokens>()!.accent,
      _brand.primary,
    );
    await expectShot(tester, 'goldens/signin_390_branded.png');
  });
}
