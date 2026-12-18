import 'package:flutter/foundation.dart';

/// C3-01: creation presets are UI configuration shortcuts over the one item
/// domain model. A preset only prefills existing fields and decides which
/// sections open; it adds no engine, table or per-preset result logic.
/// Advanced sections stay available inside every preset.
enum ItemPreset {
  visual('visual'),
  measurement('measurement'),
  functional('functional'),
  checklist('checklist');

  const ItemPreset(this.slug);

  final String slug;

  ItemPresetDefaults get defaults => switch (this) {
    ItemPreset.visual => const ItemPresetDefaults(
      showsMeasurement: false,
      advancedOpen: false,
      safetyCritical: false,
      multiPoint: false,
      maxTyreAgeYears: null,
      evidenceRequirement: 'REQUIRED',
      minPhotos: 1,
      noteRequirement: 'OPTIONAL',
      allowFreeTextNote: false,
      // Photo-on-finding: only the outcome codes a visual inspection needs.
      // The served result enum is still the authority and unknown codes are
      // dropped at save.
      // gate-allow: codes - preset defaults, not a taxonomy copy
      resultOptions: <String>[
        'NO_ISSUE_OBSERVED',
        'ATTENTION_RECOMMENDED',
        'DEFECT_FOUND',
        'NOT_APPLICABLE',
      ],
      nextStep: 'evidence',
    ),
    ItemPreset.measurement => const ItemPresetDefaults(
      showsMeasurement: true,
      advancedOpen: true,
      safetyCritical: false,
      multiPoint: true,
      maxTyreAgeYears: null,
      evidenceRequirement: 'OPTIONAL',
      minPhotos: 0,
      noteRequirement: 'OPTIONAL',
      allowFreeTextNote: false,
      resultOptions: <String>[],
      nextStep: 'bands',
    ),
    ItemPreset.functional => const ItemPresetDefaults(
      showsMeasurement: false,
      advancedOpen: false,
      safetyCritical: false,
      multiPoint: false,
      maxTyreAgeYears: null,
      evidenceRequirement: 'OPTIONAL',
      minPhotos: 0,
      noteRequirement: 'REQUIRED',
      allowFreeTextNote: false,
      // Working / not working / partial / not applicable; the served result
      // enum wins for codes it does not carry.
      // gate-allow: codes - preset defaults
      resultOptions: <String>[
        'NO_ISSUE_OBSERVED',
        'DEFECT_FOUND',
        'NOT_APPLICABLE',
      ],
      nextStep: 'fields',
    ),
    ItemPreset.checklist => const ItemPresetDefaults(
      showsMeasurement: false,
      advancedOpen: true,
      safetyCritical: false,
      multiPoint: false,
      maxTyreAgeYears: null,
      evidenceRequirement: 'NONE',
      minPhotos: 0,
      noteRequirement: 'OPTIONAL',
      allowFreeTextNote: false,
      resultOptions: <String>[],
      nextStep: 'fields',
    ),
  };
}

/// Defaults a preset fills at creation. Only defaults: every field stays
/// editable (Advanced sections) and a preset switch never overwrites a value
/// the admin already touched.
@immutable
class ItemPresetDefaults {
  const ItemPresetDefaults({
    required this.showsMeasurement,
    required this.advancedOpen,
    required this.safetyCritical,
    required this.multiPoint,
    required this.maxTyreAgeYears,
    required this.evidenceRequirement,
    required this.minPhotos,
    required this.noteRequirement,
    required this.allowFreeTextNote,
    required this.resultOptions,
    required this.nextStep,
  });

  /// Measurement unit/sensor live in the main content card.
  final bool showsMeasurement;

  /// Advanced sections start expanded.
  final bool advancedOpen;

  final bool safetyCritical;
  final bool multiPoint;
  final int? maxTyreAgeYears;
  final String evidenceRequirement;
  final int minPhotos;
  final String noteRequirement;
  final bool allowFreeTextNote;

  /// Empty means "every selectable served result option".
  final List<String> resultOptions;

  /// Editor step opened after creation (bands for measurement, evidence for
  /// visual, fields for functional/checklist).
  final String nextStep;
}
