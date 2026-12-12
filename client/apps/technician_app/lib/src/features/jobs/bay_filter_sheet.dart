import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/reference_ui.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

enum BayDayFilter { today, upcoming, unfinished, doneToday }

class BayFilterResult {
  const BayFilterResult({
    required this.day,
    required this.status,
    required this.search,
  });

  final BayDayFilter day;
  final String status;
  final String search;
}

/// Job filters in a Torque modal: free-text search plus day/status chosen
/// only from served values (status records come from statusesProvider).
Future<BayFilterResult?> showBayFilterSheet(
  BuildContext context, {
  required BayDayFilter initialDay,
  required String initialStatus,
  required String initialSearch,
  required List<ReferenceRecord> statuses,
  required bool hasMorePages,
}) {
  return showTorqueModal<BayFilterResult>(
    context: context,
    builder: (ctx) => _BayFilterSheetBody(
      initialDay: initialDay,
      initialStatus: initialStatus,
      initialSearch: initialSearch,
      statuses: statuses,
      hasMorePages: hasMorePages,
    ),
  );
}

class _BayFilterSheetBody extends StatefulWidget {
  const _BayFilterSheetBody({
    required this.initialDay,
    required this.initialStatus,
    required this.initialSearch,
    required this.statuses,
    required this.hasMorePages,
  });

  final BayDayFilter initialDay;
  final String initialStatus;
  final String initialSearch;
  final List<ReferenceRecord> statuses;
  final bool hasMorePages;

  @override
  State<_BayFilterSheetBody> createState() => _BayFilterSheetBodyState();
}

class _BayFilterSheetBodyState extends State<_BayFilterSheetBody> {
  late BayDayFilter _day = widget.initialDay;
  late String _status = widget.initialStatus;
  late final TextEditingController _search = TextEditingController(
    text: widget.initialSearch,
  );

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
  }

  void _onSearchChanged() => setState(() {});

  @override
  void dispose() {
    _search
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  String _dayLabel(UiStrings t, BayDayFilter day) => switch (day) {
    BayDayFilter.today => t(TechnicianKeys.technicianQueueSectionToday),
    BayDayFilter.upcoming => t(TechnicianKeys.technicianQueueSectionUpcoming),
    BayDayFilter.unfinished => t(
      TechnicianKeys.technicianQueueSectionUnfinished,
    ),
    BayDayFilter.doneToday => t(TechnicianKeys.technicianBayDoneToday),
  };

  void _clear() {
    Navigator.of(context).pop(
      const BayFilterResult(day: BayDayFilter.today, status: '', search: ''),
    );
  }

  void _apply() {
    Navigator.of(context).pop(
      BayFilterResult(day: _day, status: _status, search: _search.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final selectable = widget.statuses.where((s) => s.selectable).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t(TechnicianKeys.technicianBayFilterTitle),
                  style: type.section,
                ),
              ),
              TorqueButton(
                label: t(TechnicianKeys.technicianBayClear),
                variant: TorqueButtonVariant.text,
                onPressed: _clear,
              ),
            ],
          ),
          const SizedBox(height: TorqueTokens.s16),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TorqueField(
                    label: t(TechnicianKeys.search),
                    controller: _search,
                    hint: t(TechnicianKeys.technicianBaySearchHint),
                    trailing: _search.text.isEmpty
                        ? null
                        : TorqueIconButton(
                            icon: Icons.close,
                            tooltip: t(TechnicianKeys.technicianBayClear),
                            onPressed: () => _search.clear(),
                          ),
                  ),
                  if (widget.hasMorePages) ...[
                    const SizedBox(height: TorqueTokens.s12),
                    TorqueBanner(
                      message: t(TechnicianKeys.technicianBaySearchLoaded),
                      tone: TorqueBannerTone.info,
                    ),
                  ],
                  const SizedBox(height: TorqueTokens.s20),
                  Text(
                    t(TechnicianKeys.technicianBayFilterDay),
                    style: type.eyebrow,
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                  TorqueSurface(
                    padding: EdgeInsets.zero,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (
                          var i = 0;
                          i < BayDayFilter.values.length;
                          i++
                        ) ...[
                          if (i > 0)
                            const Divider(
                              height: 1,
                              thickness: 1,
                              color: TorquePalette.border,
                            ),
                          _SelectableRow(
                            title: _dayLabel(t, BayDayFilter.values[i]),
                            selected: _day == BayDayFilter.values[i],
                            onTap: () =>
                                setState(() => _day = BayDayFilter.values[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: TorqueTokens.s20),
                  Text(
                    t(TechnicianKeys.technicianBayFilterStatus),
                    style: type.eyebrow,
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                  TorqueSurface(
                    padding: EdgeInsets.zero,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SelectableRow(
                          title: t(TechnicianKeys.filterAll),
                          selected: _status.isEmpty,
                          onTap: () => setState(() => _status = ''),
                        ),
                        for (final record in selectable) ...[
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: TorquePalette.border,
                          ),
                          _SelectableRow(
                            title: referenceStatusCodeLabel(
                              widget.statuses,
                              record.code,
                              strings: t,
                            ),
                            selected:
                                normalizeStatusCode(_status) ==
                                normalizeStatusCode(record.code),
                            onTap: () => setState(() => _status = record.code),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: TorqueTokens.s16),
                ],
              ),
            ),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueButton(
            label: t(TechnicianKeys.technicianBayApply),
            expand: true,
            onPressed: _apply,
          ),
        ],
      ),
    );
  }
}

class _SelectableRow extends StatelessWidget {
  const _SelectableRow({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TorqueRow(
      title: title,
      trailing: selected
          ? const Icon(Icons.check, size: 22, color: TorquePalette.accent)
          : null,
      onTap: onTap,
    );
  }
}
