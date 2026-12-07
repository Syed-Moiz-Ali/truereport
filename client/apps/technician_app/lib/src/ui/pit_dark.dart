import 'package:flutter/material.dart';

/// Photo-lightbox palette. The markup editor is a dark room by design: the
/// photo must be the only bright thing on screen. Kept here so no screen
/// hardcodes a hex value.
abstract final class FieldworkDark {
  static const Color canvas = Color(0xFF0B0F14);
  static const Color bar = Color(0xFF11161D);
  static const Color elevated = Color(0x1FFFFFFF);
  static const Color stroke = Color(0x29FFFFFF);
  static const Color text = Color(0xFFFFFFFF);
  static const Color textMuted = Color(0xB3FFFFFF);
  static const Color textDisabled = Color(0x40FFFFFF);
  static const Color fill = Color(0x29FFFFFF);
  static const Color fillStrong = Color(0x3DFFFFFF);
}
