import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';

/// L1-01 generated-class proof: typed getters work per locale, ICU plurals
/// round-trip, and a key absent from a locale falls back to the English
/// template value (never blank) — the T-G5 fix landed structurally.
void main() {
  test('generated getters return expected en values', () async {
    final en = await TechnicianLocalizations.delegate.load(const Locale('en'));
    expect(en.technicianBayJobsCountMany('3'), '3 jobs');
    expect(en.technicianScoreHint('1', '5'), 'Allowed range 1–5');

    // Common namespace is reachable through the same public entry point.
    final commonEn = await CommonLocalizations.delegate.load(
      const Locale('en'),
    );
    expect(commonEn.buttonBack, 'Back');
    final commonAr = await CommonLocalizations.delegate.load(
      const Locale('ar'),
    );
    expect(commonAr.buttonBack, isNotEmpty);
  });

  test('missing ar key falls back to English template (never blank)', () async {
    final en = await TechnicianLocalizations.delegate.load(const Locale('en'));
    final ar = await TechnicianLocalizations.delegate.load(const Locale('ar'));
    // technicianScoreHint is absent from technician/ar.json (L0 B1.1).
    expect(ar.technicianScoreHint('1', '5'), en.technicianScoreHint('1', '5'));
    expect(ar.technicianScoreHint('1', '5'), isNotEmpty);

    final platformEn = await PlatformAdminLocalizations.delegate.load(
      const Locale('en'),
    );
    final platformEs = await PlatformAdminLocalizations.delegate.load(
      const Locale('es'),
    );
    // jobsClose is absent from platform_admin/es.json (L0 B1.1).
    expect(platformEs.jobsClose, platformEn.jobsClose);
    expect(platformEs.jobsClose, 'Close job');
  });

  test('ICU plural round-trips in en and normalized fr', () async {
    final en = await TechnicianLocalizations.delegate.load(const Locale('en'));
    expect(en.technicianDetectedCount(1), '1 Detected');
    expect(en.technicianDetectedCount(5), '5 Detected');

    final fr = await TechnicianLocalizations.delegate.load(const Locale('fr'));
    // Source fr selector {compte, pluriel, autre} is normalized to valid ICU
    // in ARB (documented waiver); clause text is preserved.
    expect(fr.technicianDetectedCount(1), '1 détecté');
    expect(fr.technicianDetectedCount(2), '2 détecté');

    final workshopFr = await WorkshopAdminLocalizations.delegate.load(
      const Locale('fr'),
    );
    final workshopEn = await WorkshopAdminLocalizations.delegate.load(
      const Locale('en'),
    );
    expect(workshopEn.dashFloorTotal(1), '1 job on the floor');
    expect(workshopFr.dashFloorTotal(2), contains('2 emplois au sol'));
  });

  test('reverse plural (en simple, ar ICU) generates from num arg', () async {
    final en = await TechnicianLocalizations.delegate.load(const Locale('en'));
    expect(en.technicianInboxUnread(3), '3 unread');
    final ar = await TechnicianLocalizations.delegate.load(const Locale('ar'));
    expect(ar.technicianInboxUnread(2), contains('2'));
    expect(ar.technicianInboxUnread(2), isNotEmpty);
  });
}
