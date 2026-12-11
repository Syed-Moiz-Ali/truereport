import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'bay_job_tile.dart';

/// Later-today grid: 2 columns at phone widths (min tile 148), 3 columns
/// at >=768. At >130% text scale the grid collapses (1 column below 900,
/// 2 above) so tiles never squeeze text out.
class BayGrid extends StatelessWidget {
  const BayGrid({required this.cars, required this.onOpenJob, super.key});

  final List<BayCompactCarData> cars;
  final ValueChanged<String> onOpenJob;

  static int columnsFor(double width, bool highScale) {
    if (highScale) return width >= TorqueTokens.bpExpanded ? 2 : 1;
    return width >= TorqueTokens.bpTablet ? 3 : 2;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
        final columns = columnsFor(constraints.maxWidth, highScale);
        final rows = <Widget>[];
        for (var i = 0; i < cars.length; i += columns) {
          final slice = cars.skip(i).take(columns).toList();
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var c = 0; c < columns; c++) ...[
                  Expanded(
                    child: c < slice.length
                        ? BayJobTile(
                            key: Key('bay_tile_${slice[c].id}'),
                            data: slice[c],
                            onTap: () => onOpenJob(slice[c].id),
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (c < columns - 1) const SizedBox(width: TorqueTokens.s12),
                ],
              ],
            ),
          );
          if (i + columns < cars.length) {
            rows.add(const SizedBox(height: TorqueTokens.s12));
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: rows,
        );
      },
    );
  }
}

/// Done-today rows: stacked 60px rows in one card surface.
class BayDoneList extends StatelessWidget {
  const BayDoneList({required this.cars, required this.onOpenJob, super.key});

  final List<BayCompactCarData> cars;
  final ValueChanged<String> onOpenJob;

  @override
  Widget build(BuildContext context) {
    return TorqueSurface(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < cars.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: TorquePalette.border,
              ),
            BayDoneRow(
              key: Key('bay_done_${cars[i].id}'),
              data: cars[i],
              onTap: () => onOpenJob(cars[i].id),
            ),
          ],
        ],
      ),
    );
  }
}
