import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';

/// App-wide light theme that aligns [WorkshopTokens] with [WsPalette].
ThemeData wsTheme() {
  final base = AppTheme.build();
  final ws =
      base.extension<WorkshopTokens>() ??
      WorkshopTokens.standard(base.textTheme);
  final others = base.extensions.values
      .where((e) => e is! WorkshopTokens)
      .toList();
  return base.copyWith(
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
}
