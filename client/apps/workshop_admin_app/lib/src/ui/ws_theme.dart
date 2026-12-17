import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';

/// App-wide light theme that aligns [WorkshopTokens] with [WsPalette].
///
/// [brand] is the active organisation's runtime brand (M4-03). The M4-03
/// engine merges it into the existing tokens; null (or an unsafe/default
/// brand) returns the kit theme untouched, so unbranded orgs render exactly
/// as before.
ThemeData wsTheme({OrgBrand? brand}) {
  final base = AppTheme.build();
  final ws =
      base.extension<WorkshopTokens>() ??
      WorkshopTokens.standard(base.textTheme);
  final others = base.extensions.values
      .where((e) => e is! WorkshopTokens)
      .toList();
  final themed = base.copyWith(
    extensions: [
      ...others,
      ws.copyWith(
        canvas: WsPalette.canvas,
        surface: WsPalette.card,
        border: WsPalette.border,
        ink: WsPalette.ink,
        muted: WsPalette.muted,
        accent: WsPalette.accent,
        accentHover: WsPalette.accentHover,
        accentSoft: WsPalette.accentSoft,
        onAccent: WsPalette.onAccent,
      ),
    ],
  );
  return BrandTheme.apply(themed, brand);
}
