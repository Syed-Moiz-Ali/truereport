import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque_palette.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/reference_ui.dart';
import 'package:technician_app/src/ui/pit.dart';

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

Future<BayFilterResult?> showBayFilterSheet(
  BuildContext context, {
  required BayDayFilter initialDay,
  required String initialStatus,
  required String initialSearch,
  required List<ReferenceRecord> statuses,
  required bool hasMorePages,
}) {
  return showModalBottomSheet<BayFilterResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: TorquePalette.transparent,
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
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _dayLabel(UiStrings t, BayDayFilter day) => switch (day) {
        BayDayFilter.today => t(TechnicianKeys.technicianQueueSectionToday),
        BayDayFilter.upcoming => t(TechnicianKeys.technicianQueueSectionUpcoming),
        BayDayFilter.unfinished => t(TechnicianKeys.technicianQueueSectionUnfinished),
        BayDayFilter.doneToday => t(TechnicianKeys.technicianBayDoneToday),
      };

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final selectable = widget.statuses.where((s) => s.selectable).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: PitSheet(
        title: t(TechnicianKeys.technicianBayFilterTitle),
        action: PitButton(
          label: t(TechnicianKeys.technicianBayClear),
          variant: PitButtonVariant.text,
          onPressed: () {
            Navigator.of(context).pop(
              const BayFilterResult(
                day: BayDayFilter.today,
                status: '',
                search: '',
              ),
            );
          },
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PitField(
                        label: t(TechnicianKeys.search),
                        controller: _search,
                        hint: t(TechnicianKeys.technicianBaySearchHint),
                        trailing: _search.text.isEmpty
                            ? null
                            : PitIconButton(
                                icon: Icons.close,
                                tooltip: t(TechnicianKeys.technicianBayClear),
                                onPressed: () => setState(() => _search.clear()),
                              ),
                      ),
                      if (widget.hasMorePages) ...[
                        SizedBox(height: pit.space.s8),
                        PitNote(
                          message: t(TechnicianKeys.technicianBaySearchLoaded),
                          tone: PitTone.neutral,
                        ),
                      ],
                      SizedBox(height: pit.space.s16),
                      Text(
                        t(TechnicianKeys.technicianBayFilterDay),
                        style: pit.type.eyebrow,
                      ),
                      SizedBox(height: pit.space.s8),
                      PitList(
                        children: [
                          for (final day in BayDayFilter.values)
                            PitRow(
                              selected: _day == day,
                              title: Text(_dayLabel(t, day), style: pit.type.body),
                              onTap: () => setState(() => _day = day),
                            ),
                        ],
                      ),
                      SizedBox(height: pit.space.s16),
                      Text(
                        t(TechnicianKeys.technicianBayFilterStatus),
                        style: pit.type.eyebrow,
                      ),
                      SizedBox(height: pit.space.s8),
                      PitList(
                        children: [
                          PitRow(
                            selected: _status.isEmpty,
                            title: Text(t(TechnicianKeys.filterAll), style: pit.type.body),
                            onTap: () => setState(() => _status = ''),
                          ),
                          for (final record in selectable)
                            PitRow(
                              selected: normalizeStatusCode(_status) ==
                                  normalizeStatusCode(record.code),
                              title: Text(
                                referenceStatusCodeLabel(
                                  widget.statuses,
                                  record.code,
                                  strings: t,
                                ),
                                style: pit.type.body,
                              ),
                              onTap: () => setState(() => _status = record.code),
                            ),
                        ],
                      ),
                      SizedBox(height: pit.space.s12),
                    ],
                  ),
                ),
              ),
              SizedBox(height: pit.space.s12),
              PitButton(
                label: t(TechnicianKeys.technicianBayApply),
                expand: true,
                onPressed: () {
                  Navigator.of(context).pop(
                    BayFilterResult(
                      day: _day,
                      status: _status,
                      search: _search.text.trim(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
