import 'package:flutter/material.dart';

import 'torque_palette.dart';
import 'torque_tokens.dart';

/// Shared agenda row (T3): leading label column 56, photo slot 52, body
/// (title 15/20 semibold max 2 lines + secondary lines), trailing column
/// 72 wide (status over chevron). The body gets the remaining width, so a
/// chip can never force the title to wrap. Min height 88, padding 12.
class TorqueAgendaRow extends StatelessWidget {
  const TorqueAgendaRow({
    required this.leadingLabel,
    required this.image,
    required this.title,
    required this.secondary,
    required this.trailing,
    this.onTap,
    this.minHeight = 88,
    super.key,
  });

  /// Leading column text (time for bay agenda, index for job items).
  final String leadingLabel;

  /// 52px slot content (vehicle photo or status dot).
  final Widget image;

  final String title;

  /// Line-2 content (plate pill + secondary text, result label, ...).
  final Widget secondary;

  /// Trailing column content, 72 wide (chip over chevron).
  final Widget trailing;

  /// Null makes the row non-interactive (read-only boards).
  final VoidCallback? onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final content = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 56,
            child: Text(
              leadingLabel,
              style: type.meta
                  .copyWith(
                    color: TorquePalette.ink2,
                    fontWeight: FontWeight.w600,
                  )
                  .tabular(),
              maxLines: 1,
            ),
          ),
          const SizedBox(width: TorqueTokens.s12),
          image,
          const SizedBox(width: TorqueTokens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: type.cardTitle.copyWith(height: 20 / 15),
                  maxLines: 2,
                ),
                const SizedBox(height: TorqueTokens.s4),
                secondary,
              ],
            ),
          ),
          const SizedBox(width: TorqueTokens.s8),
          SizedBox(width: 72, child: trailing),
        ],
      ),
    );
    if (onTap == null) {
      return Material(color: TorquePalette.surface, child: content);
    }
    return Material(
      color: TorquePalette.surface,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

/// One section-header recipe for every section at this level (T3):
/// panel title 16/22 w600 (or eyebrow micro variant) with the count/time
/// as tabular micro meta, right-aligned on the same line.
class TorqueSectionHeader extends StatelessWidget {
  const TorqueSectionHeader({this.title, this.micro, this.countText, super.key})
    : assert(title != null || micro != null);

  final String? title;
  final String? micro;
  final String? countText;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Row(
      children: [
        Expanded(
          child: Text(
            micro ?? title ?? '',
            style: micro != null ? type.eyebrow : type.panelTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (countText != null) Text(countText!, style: type.meta.tabular()),
      ],
    );
  }
}
