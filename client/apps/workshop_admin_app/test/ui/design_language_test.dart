import 'dart:io';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/overview/overview_page.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final light = math.max(l1, l2);
  final dark = math.min(l1, l2);
  return (light + 0.05) / (dark + 0.05);
}

void main() {
  test('WsShape, WsType, and WCAG contrast meet The Bench contract', () {
    expect(WsShape.card, greaterThanOrEqualTo(20));
    expect(WsShape.large, greaterThanOrEqualTo(20));
    expect(WsShape.sheet, greaterThanOrEqualTo(20));
    expect(WsShape.pill, 999);

    expect(WsPalette.page, const Color(0xFFFFFFFF));
    final argb = WsPalette.canvas.toARGB32();
    final r = (argb >> 16) & 0xff;
    final g = (argb >> 8) & 0xff;
    final b = argb & 0xff;
    expect(
      math.max(r, math.max(g, b)) - math.min(r, math.min(g, b)),
      lessThanOrEqualTo(4),
      reason: 'WsPalette.canvas must be neutral, not warm',
    );

    final theme = wsTheme();
    final ws = theme.extension<WorkshopTokens>()!;
    final type = WsType(ws);
    expect(type.body.fontSize, greaterThanOrEqualTo(16));
    expect(type.cardTitle.fontSize, greaterThanOrEqualTo(16));
    expect(type.meta.fontSize, greaterThanOrEqualTo(13));
    expect(type.heroNumber.fontSize, 40);

    expect(
      _contrastRatio(WsPalette.ink, WsPalette.card),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(WsPalette.muted, WsPalette.card),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(WsPalette.onAccent, WsPalette.accent),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('no warm hex values remain anywhere in lib/', () {
    final warmHex = RegExp(
      r'(F4F0E8|F7F5F1|EAE5DC|FAF8F3|F7F4EE)',
      caseSensitive: false,
    );
    for (final entity
        in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!entity.path.endsWith('.dart')) continue;
      expect(
        warmHex.hasMatch(entity.readAsStringSync()),
        isFalse,
        reason: 'Warm hex remained in ${entity.path}',
      );
    }
  });

  test('no raw Color(0x...) in feature code or ui primitives outside ws_palette.dart', () {
    final dirs = <Directory>[
      Directory('lib/src/features/overview'),
      Directory('lib/src/ui'),
    ];
    for (final dir in dirs) {
      for (final entity in dir.listSync(recursive: true).whereType<File>()) {
        if (!entity.path.endsWith('.dart')) continue;
        if (entity.path.endsWith('ws_palette.dart')) continue;
        expect(
          entity.readAsStringSync().contains('Color(0x'),
          isFalse,
          reason: 'Unexpected raw hex colour in ${entity.path}',
        );
      }
    }
  });

  testWidgets('Overview renders hero gradient and phone dock uses BackdropFilter', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );

    expect(find.byType(BackdropFilter), findsOneWidget);

    final heroFinder = find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final dec = widget.decoration;
      return dec is BoxDecoration && dec.gradient == WsPalette.heroGradient;
    });
    expect(
      find.descendant(of: find.byType(OverviewPage), matching: heroFinder),
      findsOneWidget,
    );
  });
}
