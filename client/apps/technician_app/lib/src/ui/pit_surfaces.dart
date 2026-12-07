import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit_controls.dart';
import 'package:technician_app/src/ui/pit_theme.dart';
import 'package:technician_app/src/ui/pit_tokens.dart';

class PitCard extends StatelessWidget {
  const PitCard({
    required this.child,
    this.padding,
    this.tint,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? tint;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Semantics(
      container: semanticLabel != null,
      label: semanticLabel,
      child: Container(
        padding: padding ?? EdgeInsetsDirectional.all(pit.space.s16),
        decoration: BoxDecoration(
          color: tint ?? pit.colors.surface,
          borderRadius: BorderRadius.circular(pit.radius.card),
          border: Border.all(color: pit.colors.border),
        ),
        child: child,
      ),
    );
  }
}

enum PitRowStyle { plain, card }

class PitList extends StatelessWidget {
  const PitList({
    required this.children,
    this.padding,
    this.semanticLabel,
    super.key,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitCard(
      padding: padding ?? EdgeInsets.zero,
      semanticLabel: semanticLabel,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(pit.radius.card),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i < children.length - 1) const PitDivider(indent: true),
            ],
          ],
        ),
      ),
    );
  }
}

class PitRow extends StatelessWidget {
  const PitRow({
    required this.title,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.style = PitRowStyle.plain,
    this.minHeight = PitTokens.listRowHeight,
    super.key,
  });

  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final PitRowStyle style;
  final double minHeight;

  static const double _selectedBarWidth = 3;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final isCard = style == PitRowStyle.card;
    final effectiveLeading = leading ??
        (!isCard && selected
            ? Icon(Icons.check, size: pit.space.s20, color: pit.colors.ink)
            : null);

    final decoration = isCard
        ? BoxDecoration(
            color: selected ? pit.colors.accentSubtle : pit.colors.surface,
            borderRadius: BorderRadius.circular(pit.radius.control),
            border: Border.all(
              color: selected ? pit.colors.ink : pit.colors.border,
              width: selected ? PitTokens.focusRingWidth : 1,
            ),
          )
        : BoxDecoration(
            color: selected ? pit.colors.accentSubtle : null,
            border: selected
                ? BorderDirectional(
                    start: BorderSide(
                      color: pit.colors.ink,
                      width: _selectedBarWidth,
                    ),
                  )
                : null,
          );

    final row = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: pit.space.s16,
        vertical: pit.space.s12,
      ),
      decoration: decoration,
      child: Row(
        children: [
          if (effectiveLeading != null) ...[
            effectiveLeading,
            SizedBox(width: pit.space.s12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                title,
                if (subtitle != null) ...[
                  SizedBox(height: pit.space.s4),
                  subtitle!,
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            SizedBox(width: pit.space.s12),
            trailing!,
          ],
        ],
      ),
    );

    if (onTap == null) return row;
    return PitPress(
      onTap: onTap,
      selected: selected,
      radius: isCard ? pit.radius.control : 0,
      child: row,
    );
  }
}

class PitDivider extends StatelessWidget {
  const PitDivider({this.indent = false, super.key});

  final bool indent;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent ? pit.space.s16 : 0),
      child: Container(
        height: PitTokens.dividerThickness,
        color: pit.colors.border,
      ),
    );
  }
}

class PitSectionHeader extends StatelessWidget {
  const PitSectionHeader({
    required this.title,
    this.meta,
    this.trailing,
    super.key,
  });

  final String title;
  final String? meta;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: pit.type.section),
              if (meta != null) ...[
                SizedBox(height: pit.space.s4),
                Text(meta!, style: pit.type.meta),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class PitPageHeader extends StatelessWidget {
  const PitPageHeader({
    required this.eyebrow,
    required this.title,
    this.meta,
    this.actions = const <Widget>[],
    super.key,
  });

  final String eyebrow;
  final String title;
  final String? meta;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eyebrow, style: pit.type.eyebrow),
              SizedBox(height: pit.space.s4),
              Text(title, style: pit.type.page),
              if (meta != null) ...[
                SizedBox(height: pit.space.s4),
                Text(meta!, style: pit.type.meta),
              ],
            ],
          ),
        ),
        if (actions.isNotEmpty) ...[
          SizedBox(width: pit.space.s12),
          Row(mainAxisSize: MainAxisSize.min, children: actions),
        ],
      ],
    );
  }
}

class PitTopBar extends StatelessWidget {
  const PitTopBar({
    this.title,
    this.subtitle,
    this.leading,
    this.actions = const <Widget>[],
    super.key,
  });

  final String? title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Container(
      constraints: BoxConstraints(minHeight: pit.sizes.topBar),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: pit.space.s16,
        vertical: pit.space.s8,
      ),
      decoration: BoxDecoration(
        color: pit.colors.surface,
        border: Border(bottom: BorderSide(color: pit.colors.border)),
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            SizedBox(width: pit.space.s12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) Text(title!, style: pit.type.title),
                if (subtitle != null) Text(subtitle!, style: pit.type.meta),
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            SizedBox(width: pit.space.s8),
            Row(mainAxisSize: MainAxisSize.min, children: actions),
          ],
        ],
      ),
    );
  }
}

class PitPlate extends StatelessWidget {
  const PitPlate({
    required this.plate,
    this.dense = false,
    this.semanticLabel,
    super.key,
  });

  final String plate;
  final bool dense;
  final String? semanticLabel;

  static const double _denseHeight = 24;
  static const double _denseFontSize = 11.5;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Semantics(
      label: semanticLabel ?? plate,
      excludeSemantics: true,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Container(
          constraints: BoxConstraints(
            minHeight: dense ? _denseHeight : PitTokens.plateHeight,
          ),
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: dense ? pit.space.s8 : pit.space.s8,
            vertical: dense ? 2 : pit.space.s4,
          ),
          decoration: BoxDecoration(
            color: pit.colors.surfaceMuted,
            borderRadius: BorderRadius.circular(pit.radius.plate),
            border: Border.all(
              color: dense ? pit.colors.border : pit.colors.borderStrong,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              plate.toUpperCase(),
              maxLines: 1,
              softWrap: false,
              style: pit.type.bodySm.copyWith(
                fontSize: dense ? _denseFontSize : null,
                fontWeight: FontWeight.w700,
                color: pit.colors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PitKeyValue extends StatelessWidget {
  const PitKeyValue({
    required this.label,
    required this.value,
    super.key,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(label, style: pit.type.bodySm.copyWith(color: pit.colors.ink2)),
        ),
        SizedBox(width: pit.space.s12),
        Expanded(
          flex: 6,
          child: Text(value, style: pit.type.body.copyWith(color: pit.colors.ink)),
        ),
      ],
    );
  }
}

class PitJobHeader extends StatelessWidget {
  const PitJobHeader({
    required this.vehicle,
    required this.plate,
    this.meta,
    this.compactMeta,
    this.leading,
    this.trailingAction,
    super.key,
  });

  final String vehicle;
  final String plate;
  final String? meta;
  final String? compactMeta;
  final Widget? leading;
  final Widget? trailingAction;

  static const double _maxHeight = 96;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final compact = MediaQuery.sizeOf(context).width < PitTokens.bpMedium;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final displayMeta = compact ? (compactMeta ?? meta) : meta;

    return Container(
      constraints: BoxConstraints(
        minHeight: pit.sizes.topBar,
        maxHeight: (compact || highScale) ? double.infinity : _maxHeight,
      ),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: compact ? pit.space.s16 : 0,
        vertical: pit.space.s8,
      ),
      decoration: BoxDecoration(
        color: pit.colors.surface,
        border: Border(bottom: BorderSide(color: pit.colors.border)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: PitTokens.widthBoard),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                SizedBox(width: pit.space.s8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        vehicle,
                        maxLines: 2,
                        textAlign: Directionality.of(context) == TextDirection.rtl
                            ? TextAlign.right
                            : TextAlign.left,
                        style: pit.type.title,
                      ),
                    ),
                    SizedBox(height: pit.space.s4),
                    if (compact || highScale)
                      Wrap(
                        spacing: pit.space.s8,
                        runSpacing: pit.space.s4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          PitPlate(plate: plate, dense: true),
                          if (displayMeta != null)
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                displayMeta,
                                maxLines: 2,
                                style: pit.type.meta,
                              ),
                            ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          PitPlate(plate: plate, dense: true),
                          if (displayMeta != null) ...[
                            SizedBox(width: pit.space.s8),
                            Flexible(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  displayMeta,
                                  maxLines: 1,
                                  style: pit.type.meta,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
              if (trailingAction != null) ...[
                SizedBox(width: pit.space.s8),
                trailingAction!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
