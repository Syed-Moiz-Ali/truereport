import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

class BayTopBar extends StatelessWidget {
  const BayTopBar({
    super.key,
    required this.title,
    required this.dateLabel,
    required this.filterTooltip,
    required this.notificationsTooltip,
    required this.filterCount,
    required this.onFilter,
    required this.onNotifications,
  });

  final String title;
  final String dateLabel;
  final String filterTooltip;
  final String notificationsTooltip;
  final int filterCount;
  final VoidCallback onFilter;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 56),
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(bottom: BorderSide(color: TorquePalette.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                TorqueTokens.s16,
                TorqueTokens.s8,
                TorqueTokens.s16,
                TorqueTokens.s8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: type.page),
                        Text(dateLabel, style: type.meta),
                      ],
                    ),
                  ),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      TorqueIconButton(
                        key: const Key('bay-filter-button'),
                        icon: Icons.filter_list,
                        tooltip: filterTooltip,
                        onPressed: onFilter,
                      ),
                      if (filterCount > 0)
                        PositionedDirectional(
                          end: 2,
                          top: 2,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 18),
                            height: 18,
                            padding: const EdgeInsets.symmetric(
                              horizontal: TorqueTokens.s4,
                            ),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: TorquePalette.warning,
                              borderRadius: BorderRadius.circular(
                                TorqueTokens.radiusPill,
                              ),
                            ),
                            child: Text(
                              '$filterCount',
                              style: type.micro
                                  .copyWith(color: TorquePalette.onAccent)
                                  .tabular(),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  TorqueIconButton(
                    key: const Key('bay-bell-button'),
                    icon: Icons.notifications_none,
                    tooltip: notificationsTooltip,
                    onPressed: onNotifications,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
