import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit_theme.dart';

class PitMark extends StatelessWidget {
  const PitMark({super.key});

  static const double _size = 40;
  static const double _radius = 12;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color: pit.colors.accent,
        borderRadius: BorderRadius.circular(_radius),
      ),
      alignment: Alignment.center,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          'TR',
          style: pit.type.title.copyWith(
            color: pit.colors.onAccent,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class PitWordmark extends StatelessWidget {
  const PitWordmark({
    this.brand = 'TrueReport',
    this.role = 'TECHNICIAN',
    super.key,
  });

  final String brand;
  final String role;

  static const double _brandSize = 18;
  static const double _roleSize = 10.5;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PitMark(),
        SizedBox(width: pit.space.s12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              brand,
              style: pit.type.section.copyWith(
                fontSize: _brandSize,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              role,
              style: pit.type.eyebrow.copyWith(
                fontSize: _roleSize,
                color: pit.colors.ink2,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
