import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:reference_data/reference_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:technician_app/src/reference_ui.dart';
import 'package:uuid/uuid.dart';

export 'item_assessment_logic.dart'
    show
        EvidenceRequirement,
        resultSeverityRank,
        worstBandForValues,
        isNetworkFailure,
        fieldErrorsByCode;
export 'item_score.dart' show scoreBandForResult;

/// Stable category icon mapping. The server sends an `iconCode`; widgets must
/// never infer an icon from a category label.
IconData categoryIconFor(String? iconCode) {
  final code = (iconCode ?? '').trim().toUpperCase();
  return switch (code) {
    'EXTERIOR' || 'BODY' => Icons.directions_car_outlined,
    'INTERIOR' || 'CABIN' => Icons.chair_outlined,
    'ENGINE' || 'ENGINE_BAY' => Icons.settings_outlined,
    'MECHANICAL' => Icons.build_outlined,
    'ELECTRICAL' || 'BATTERY' => Icons.bolt_outlined,
    'BRAKES' || 'BRAKE' => Icons.disc_full_outlined,
    'TIRES' || 'TYRES' || 'WHEELS' => Icons.trip_origin_outlined,
    'SUSPENSION' => Icons.compress_outlined,
    'TRANSMISSION' => Icons.settings_input_component_outlined,
    'FLUIDS' || 'FLUID' => Icons.water_drop_outlined,
    'COOLING' || 'AC' || 'HVAC' => Icons.ac_unit_outlined,
    'OBD' || 'DIAGNOSTICS' => Icons.computer_outlined,
    'LIGHTING' || 'LIGHTS' => Icons.lightbulb_outline,
    'SAFETY' => Icons.health_and_safety_outlined,
    'EQUIPMENT' => Icons.handyman_outlined,
    _ => Icons.checklist_rounded,
  };
}

String evidenceTypeLabel(Iterable<ReferenceRecord>? records, String type) =>
    referenceStatusCodeLabel(records, type);

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

Future<({int width, int height})?> decodeImageSize(List<int> bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
    );
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final size = (width: image.width, height: image.height);
    image.dispose();
    codec.dispose();
    return size;
  } on Object {
    return null;
  }
}

String mimeForPath(
  String? path, {
  String fallback = 'application/octet-stream',
}) {
  final lower = (path ?? '').toLowerCase();
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  if (lower.endsWith('.heic')) {
    return 'image/heic';
  }
  if (lower.endsWith('.heif')) {
    return 'image/heif';
  }
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  if (lower.endsWith('.mp4')) {
    return 'video/mp4';
  }
  if (lower.endsWith('.webm')) {
    return 'video/webm';
  }
  if (lower.endsWith('.mov')) {
    return 'video/quicktime';
  }
  if (lower.endsWith('.pdf')) {
    return 'application/pdf';
  }
  return fallback;
}

String prettyPayload(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) {
    return '';
  }
  try {
    return const JsonEncoder.withIndent('  ').convert(jsonDecode(text));
  } on Object {
    return text;
  }
}

class DeviceIdentity {
  static const _key = 'truereport.technician.device_id';
  static String? _cached;

  static Future<String> deviceId() async {
    final cached = _cached;
    if (cached != null) {
      return cached;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      var value = prefs.getString(_key);
      if (value == null || value.isEmpty) {
        value = const Uuid().v4();
        await prefs.setString(_key, value);
      }
      _cached = value;
      return value;
    } on Object {
      // Plugin unavailable (e.g. widget tests): keep a session-stable id.
      final value = const Uuid().v4();
      _cached = value;
      return value;
    }
  }
}
