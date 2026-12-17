import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/auth/signin/technician_sign_in_page.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../auth/support/auth_sample.dart';

const OrgBrand _brand = OrgBrand(
  brandName: 'Al Quoz Auto Care',
  primary: Color(0xFF1D4ED8),
  accent: Color(0xFFB45309),
);

class _BrandedAuth extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'token',
    refreshToken: 'refresh',
    user: User(
      id: 'tech-17',
      email: 'ahmed@workshop.ae',
      displayName: 'Ahmed Al Mansoori',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-1',
        workshopName: 'Al Quoz Auto Care',
        role: Role.technician,
      ),
    ],
    organisations: <OrganisationMembership>[
      OrganisationMembership(
        id: 'org-a',
        name: 'Al Quoz Auto Care',
        role: Role.technician,
      ),
    ],
    activeOrganisationId: 'org-a',
  );
}

void main() {
  final ThemeData kit = buildTorqueTheme(AppTheme.light);

  test('null source returns the Torque theme unchanged (identical)', () {
    expect(identical(BrandTheme.apply(kit, null), kit), isTrue);
  });

  test('cached brand applies colour tokens but keeps the Torque kit', () {
    final themed = BrandTheme.apply(kit, _brand);
    expect(themed.colorScheme.primary, _brand.primary);
    expect(
      themed.colorScheme.primaryContainer,
      isNot(kit.colorScheme.primaryContainer),
    );
    // TorqueTheme overrides ThemeExtension.type with its TorqueType field, so
    // it is keyed by that instance and looked up by value (context.torque
    // falls back when the lookup misses). The engine must preserve it.
    final themedTorque = themed.extensions.values
        .whereType<TorqueTheme>()
        .single;
    final kitTorque = kit.extensions.values.whereType<TorqueTheme>().single;
    expect(themedTorque.type, same(kitTorque.type));
    expect(themed.textTheme, kit.textTheme);
    expect(themed.scaffoldBackgroundColor, kit.scaffoldBackgroundColor);
  });

  testWidgets('branded theme reaches the sign-in surface', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const data = PreviewAuthData(arabic: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_BrandedAuth.new),
          orgBrandCacheProvider.overrideWithValue(
            OrgBrandCache.memory(<String, OrgBrand>{'org-a': _brand}),
          ),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final brand = ref.watch(orgBrandProvider);
            return UiStringsScope(
              strings: UiStrings.fromMessages(data.messages),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: BrandTheme.apply(
                  buildTorqueTheme(AppTheme.light),
                  brand,
                ),
                locale: const Locale('en'),
                supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
                localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                  GlobalMaterialLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                ],
                home: const TechnicianSignInPage(),
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(tester.takeException(), isNull);
    final editable = tester.widget<EditableText>(
      find.byType(EditableText).first,
    );
    expect(editable.cursorColor, _brand.primary);
  });
}
