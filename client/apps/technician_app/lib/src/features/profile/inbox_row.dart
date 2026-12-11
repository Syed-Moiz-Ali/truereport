import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'inbox_format.dart';

/// One inbox row (T7), 72–80px: unread dot on the leading edge, 48px
/// type icon tile, semibold title (2 lines), muted body (2 lines),
/// absolute time meta at the end. Read rows render slightly muted.
/// Tapping marks the item read (handled by the page); no detail
/// screen exists to open. At >130% text scale the time meta moves
/// under the body so title/body keep the full row width and nothing
/// breaks mid-word.
class InboxRow extends StatelessWidget {
  const InboxRow({required this.item, required this.onTap, super.key});

  final InboxItemViewModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final titleColor = item.unread ? TorquePalette.ink : TorquePalette.muted;
    final timeText = item.timeLabel.trim();
    final semanticsLabel = item.unread
        ? '${item.title} · ${t(TechnicianKeys.technicianInboxUnread, {'count': 1})}'
        : item.title;
    return Material(
      color: TorquePalette.transparent,
      child: Semantics(
        label: semanticsLabel,
        child: InkWell(
          key: ValueKey<String>('inbox-row-${item.id}'),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: TorqueTokens.s16,
              vertical: TorqueTokens.s12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 8,
                  child: item.unread
                      ? Container(
                          key: ValueKey<String>('inbox-unread-dot-${item.id}'),
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(top: 6),
                          decoration: const BoxDecoration(
                            color: TorquePalette.accent,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: TorqueTokens.s8),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: item.unread
                        ? TorquePalette.accentSoft
                        : TorquePalette.sunken,
                    borderRadius: BorderRadius.circular(
                      TorqueTokens.radiusField,
                    ),
                  ),
                  child: Icon(
                    item.icon,
                    size: 22,
                    color: item.unread
                        ? TorquePalette.accent
                        : TorquePalette.muted,
                  ),
                ),
                const SizedBox(width: TorqueTokens.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        style: type.cardTitle.copyWith(color: titleColor),
                        maxLines: 2,
                      ),
                      if (item.body.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.body.trim(),
                          style: type.meta.copyWith(color: TorquePalette.muted),
                          maxLines: 2,
                        ),
                      ],
                      if (highScale && timeText.isNotEmpty) ...[
                        const SizedBox(height: TorqueTokens.s4),
                        Text(
                          timeText,
                          style: type.meta
                              .copyWith(color: TorquePalette.muted)
                              .tabular(),
                          maxLines: 2,
                        ),
                      ],
                    ],
                  ),
                ),
                if (!highScale && timeText.isNotEmpty) ...[
                  const SizedBox(width: TorqueTokens.s12),
                  Flexible(
                    child: Text(
                      timeText,
                      style: type.meta.copyWith(color: TorquePalette.muted),
                      textAlign: TextAlign.end,
                      maxLines: 2,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
