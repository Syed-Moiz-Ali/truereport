/// Pit Lane — Bay Board proof harness (no production app wiring).
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/ui/pit.dart';

Future<void> _pumpProof(
  WidgetTester tester, {
  required Widget child,
  required double width,
  required double height,
  bool rtl = false,
}) async {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildPitTheme(AppTheme.light),
      locale: Locale(rtl ? 'ar' : 'en'),
      supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, widget) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: widget ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        backgroundColor: PitTokens.canvas,
        body: SafeArea(child: child),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 260));
}

Widget _styleTile(BuildContext context) {
  final pit = context.pit;
  final controller = TextEditingController(text: 'Brake line chafing near mount');
  return SingleChildScrollView(
    padding: EdgeInsetsDirectional.all(pit.space.s16),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: PitTokens.widthBoard),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PitPageHeader(
              eyebrow: 'BAY BOARD FOUNDATION',
              title: 'Style tile & primitives',
              meta: 'Plus Jakarta Sans · Tabular numerals · Warm paper canvas',
            ),
            SizedBox(height: pit.space.s16),
            PitCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('85', style: pit.type.heroNumeral),
                  Text('Toyota Land Cruiser 2023', style: pit.type.page),
                  Text('Brake lines and hoses', style: pit.type.section),
                  Text('Body 15/22 — Clear, calm workshop copy.', style: pit.type.body),
                  Text('Meta 12.5/17 — 12 of 30 assessed', style: pit.type.meta),
                ],
              ),
            ),
            SizedBox(height: pit.space.s16),
            Wrap(
              spacing: pit.space.s12,
              runSpacing: pit.space.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: const [
                PitLiveMark(label: 'LIVE'),
                PitPlate(plate: 'AUD-354626'),
                PitPlate(plate: 'DXB-88210', dense: true),
                PitStatus(label: 'Scheduled', tone: PitTone.neutral),
                PitStatus(label: 'Synced', tone: PitTone.success),
                PitPill(label: 'Safety critical', tone: PitTone.critical),
              ],
            ),
            SizedBox(height: pit.space.s16),
            const PitMiniProgress(done: 12, total: 30),
            SizedBox(height: pit.space.s16),
            Row(
              children: [
                Expanded(child: PitButton(label: 'Continue', onPressed: () {})),
                SizedBox(width: pit.space.s8),
                PitButton(label: 'Summary', variant: PitButtonVariant.tonal, onPressed: () {}),
                SizedBox(width: pit.space.s8),
                PitButton(label: 'Skip', variant: PitButtonVariant.ghost, onPressed: () {}),
              ],
            ),
            SizedBox(height: pit.space.s16),
            PitField(
              label: 'Technician note',
              controller: controller,
              hint: 'Describe what you observed',
              helper: 'Included in the handover report.',
            ),
            SizedBox(height: pit.space.s16),
            const PitNote(
              message: 'Offline mode: changes are queued on this device.',
              tone: PitTone.warning,
            ),
            SizedBox(height: pit.space.s16),
            Row(
              children: [
                Expanded(
                  child: PitCarTile(
                    variant: PitCarTileVariant.compact,
                    time: '10:30',
                    vehicle: 'Nissan Patrol 2024',
                    plate: 'DXB-88210',
                    statusLabel: 'Scheduled',
                    statusTone: PitTone.neutral,
                    total: 30,
                    progressText: '0 of 30',
                    onTap: () {},
                  ),
                ),
                SizedBox(width: pit.space.s12),
                Expanded(
                  child: PitSectionTile(
                    title: 'Brakes & Tyres',
                    done: 3,
                    total: 5,
                    selected: true,
                    onTap: () {},
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _navBadgeIcon(
  BuildContext context, {
  required IconData icon,
  required bool active,
  bool showWarningDot = false,
}) {
  final pit = context.pit;
  final (warnFg, _) = pit.tones.pair(PitTone.warning);
  return Container(
    width: 64,
    height: 28,
    decoration: BoxDecoration(
      color: active ? pit.colors.accentSubtle : null,
      borderRadius: BorderRadius.circular(pit.radius.pill),
    ),
    alignment: Alignment.center,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon, size: 22, color: active ? pit.colors.accent : pit.colors.ink2),
        if (showWarningDot)
          PositionedDirectional(
            end: -4,
            top: -2,
            child: Container(
              width: pit.space.s8,
              height: pit.space.s8,
              decoration: BoxDecoration(color: warnFg, shape: BoxShape.circle),
            ),
          ),
      ],
    ),
  );
}

Widget _proofDock(BuildContext context, {required bool rtl}) {
  final pit = context.pit;
  Widget tab(String label, IconData icon, {bool active = false, bool badge = false}) {
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _navBadgeIcon(context, icon: icon, active: active, showWarningDot: badge),
          SizedBox(height: pit.space.s4),
          Text(
            label,
            style: pit.type.eyebrow.copyWith(
              fontSize: 11.5,
              letterSpacing: 0,
              color: active ? pit.colors.accent : pit.colors.ink2,
            ),
          ),
        ],
      ),
    );
  }

  return Container(
    key: const Key('proof_dock'),
    height: pit.sizes.dock,
    decoration: BoxDecoration(
      color: pit.colors.surface,
      border: Border(top: BorderSide(color: pit.colors.border)),
    ),
    child: Row(
      children: [
        tab(rtl ? 'الحظيرة' : 'Bay', Icons.garage_outlined, active: true),
        tab(rtl ? 'المزامنة' : 'Sync', Icons.sync, badge: true),
        tab(rtl ? 'الملف' : 'Profile', Icons.person_outline),
      ],
    ),
  );
}

Widget _proofRail(BuildContext context, {required bool rtl}) {
  final pit = context.pit;
  Widget item(String label, IconData icon, {bool active = false, bool badge = false}) {
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(vertical: pit.space.s8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _navBadgeIcon(context, icon: icon, active: active, showWarningDot: badge),
          SizedBox(height: pit.space.s4),
          Text(
            label,
            style: pit.type.eyebrow.copyWith(
              fontSize: 10.5,
              letterSpacing: 0,
              color: active ? pit.colors.accent : pit.colors.ink2,
            ),
          ),
        ],
      ),
    );
  }

  return Container(
    width: PitTokens.widthRail,
    decoration: BoxDecoration(
      color: pit.colors.surface,
      border: BorderDirectional(end: BorderSide(color: pit.colors.border)),
    ),
    child: Column(
      children: [
        SizedBox(height: pit.space.s16),
        item(rtl ? 'الحظيرة' : 'Bay', Icons.garage_outlined, active: true),
        item(rtl ? 'المزامنة' : 'Sync', Icons.sync, badge: true),
        item(rtl ? 'الملف' : 'Profile', Icons.person_outline),
      ],
    ),
  );
}

Widget _bayHome(BuildContext context, {required bool wide, required bool rtl}) {
  final pit = context.pit;
  final liveTile = PitCarTile(
    key: const Key('bay_live_tile'),
    variant: PitCarTileVariant.live,
    time: '09:00',
    vehicle: 'Toyota Land Cruiser 2023',
    plate: 'AUD-354626',
    statusLabel: rtl ? 'مباشر' : 'LIVE',
    done: 12,
    total: 30,
    customer: 'Ahmed Al Mansoori',
    jobRef: 'JOB-10485',
    progressText: rtl ? '١٢ من ٣٠' : '12 of 30',
    actionLabel: rtl ? 'متابعة الفحص' : 'Continue inspection',
    onTap: () {},
  );

  final shiftSummary = Text(
    rtl ? '٣ للبدء · ١ قيد التنفيذ · ١ مكتمل' : '3 to start · 1 in progress · 1 done',
    style: pit.type.bodySm.copyWith(color: pit.colors.ink2, fontWeight: FontWeight.w700),
  );

  final upcomingTiles = [
    PitCarTile(
      key: const Key('bay_tile_1'),
      variant: PitCarTileVariant.compact,
      time: '10:30',
      vehicle: 'Nissan Patrol 2024',
      plate: 'DXB-88210',
      statusLabel: rtl ? 'مجدول' : 'Scheduled',
      statusTone: PitTone.neutral,
      total: 30,
      progressText: rtl ? '٠ من ٣٠' : '0 of 30',
      onTap: () {},
    ),
    PitCarTile(
      key: const Key('bay_tile_2'),
      variant: PitCarTileVariant.compact,
      time: '13:00',
      vehicle: 'Lexus LX 600 2023',
      plate: 'SHJ-44109',
      statusLabel: rtl ? 'مجدول' : 'Scheduled',
      statusTone: PitTone.neutral,
      total: 30,
      progressText: rtl ? '٠ من ٣٠' : '0 of 30',
      onTap: () {},
    ),
    PitCarTile(
      key: const Key('bay_tile_3'),
      variant: PitCarTileVariant.compact,
      time: '15:00',
      vehicle: 'Toyota Corolla 2024',
      plate: 'DXB-556210',
      statusLabel: rtl ? 'مجدول' : 'Scheduled',
      statusTone: PitTone.neutral,
      total: 30,
      progressText: rtl ? '٠ من ٣٠' : '0 of 30',
      onTap: () {},
    ),
  ];

  final doneRow = PitCarTile(
    variant: PitCarTileVariant.done,
    time: '',
    vehicle: rtl ? 'مكتمل اليوم · ١' : 'Done today · 1',
    plate: '',
    statusLabel: '',
    total: 0,
    onTap: () {},
  );

  final topBar = Container(
    width: double.infinity,
    color: pit.colors.surface,
    alignment: Alignment.center,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: PitTokens.widthBoard),
      child: PitTopBar(
        title: rtl ? 'الحظيرة' : 'Bay',
        subtitle: rtl ? 'الأربعاء ١٢ مارس' : 'Wed 12 Mar',
        actions: [
          PitIconButton(icon: Icons.filter_list, tooltip: 'Filter', onPressed: () {}),
          SizedBox(width: pit.space.s8),
          PitIconButton(icon: Icons.notifications_none, tooltip: 'Notifications', onPressed: () {}),
        ],
      ),
    ),
  );

  if (!wide) {
    return Column(
      children: [
        topBar,
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.fromSTEB(
              pit.space.s16,
              pit.space.s16,
              pit.space.s16,
              pit.sizes.dock + pit.space.s16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                liveTile,
                SizedBox(height: pit.space.s12),
                shiftSummary,
                SizedBox(height: pit.space.s16),
                PitSectionHeader(
                  title: rtl ? 'لاحقاً اليوم' : 'Later today',
                  meta: rtl ? '٣ مجدولة' : '3 scheduled',
                ),
                SizedBox(height: pit.space.s12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: upcomingTiles[0]),
                    SizedBox(width: pit.space.s12),
                    Expanded(child: upcomingTiles[1]),
                  ],
                ),
                SizedBox(height: pit.space.s12),
                Row(
                  children: [
                    Expanded(child: upcomingTiles[2]),
                    SizedBox(width: pit.space.s12),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ),
                SizedBox(height: pit.space.s16),
                doneRow,
                SizedBox(height: pit.space.s16),
                const PitDivider(key: Key('bay_end_rule')),
              ],
            ),
          ),
        ),
        _proofDock(context, rtl: rtl),
      ],
    );
  }

  return Row(
    children: [
      _proofRail(context, rtl: rtl),
      Expanded(
        child: Column(
          children: [
            topBar,
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.symmetric(vertical: pit.space.s24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: PitTokens.widthBoard),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: 720, child: liveTile),
                            SizedBox(width: pit.space.s20),
                            Expanded(
                              child: PitCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('Today', style: pit.type.section),
                                    SizedBox(height: pit.space.s16),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('3', style: pit.type.display),
                                              Text('To start', style: pit.type.meta),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('1', style: pit.type.display.copyWith(color: pit.colors.accent)),
                                              Text('In progress', style: pit.type.meta),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('1', style: pit.type.display),
                                              Text('Done', style: pit.type.meta),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: pit.space.s24),
                        const PitSectionHeader(title: 'Later today', meta: '3 scheduled'),
                        SizedBox(height: pit.space.s12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: upcomingTiles[0]),
                            SizedBox(width: pit.space.s12),
                            Expanded(child: upcomingTiles[1]),
                            SizedBox(width: pit.space.s12),
                            Expanded(child: upcomingTiles[2]),
                          ],
                        ),
                        SizedBox(height: pit.space.s16),
                        doneRow,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _jobBoard(BuildContext context, {required bool wide, required bool rtl}) {
  final pit = context.pit;
  final sections = [
    PitSectionTile(title: rtl ? 'مجموعة الحركة' : 'Powertrain', done: 0, total: 6, onTap: () {}),
    PitSectionTile(title: rtl ? 'التعليق والتوجيه' : 'Suspension & Steering', done: 0, total: 5, onTap: () {}),
    PitSectionTile(title: rtl ? 'الفرامل والإطارات' : 'Brakes & Tyres', done: 3, total: 5, selected: true, onTap: () {}),
    PitSectionTile(title: rtl ? 'الكهرباء' : 'Electrical', done: 0, total: 5, onTap: () {}),
    PitSectionTile(title: rtl ? 'الهيكل والداخلية' : 'Body & Interior', done: 0, total: 5, onTap: () {}),
    PitSectionTile(title: rtl ? 'اختبار الطريق' : 'Road Test', done: 0, total: 4, onTap: () {}),
  ];

  final itemRows = PitList(
    children: [
      PitItemRow(
        key: const Key('job_item_1'),
        index: 1,
        title: rtl ? 'خطوط وخراطيم الفرامل' : 'Brake lines and hoses',
        status: PitItemStatus.current,
        current: true,
        safetyCritical: true,
        onTap: () {},
      ),
      PitItemRow(
        key: const Key('job_item_2'),
        index: 2,
        title: rtl ? 'حساسات ABS' : 'ABS sensors',
        status: PitItemStatus.pending,
        onTap: () {},
      ),
      PitItemRow(
        key: const Key('job_item_3'),
        index: 3,
        title: rtl ? 'الأسطوانة الرئيسية' : 'Master cylinder',
        status: PitItemStatus.pending,
        onTap: () {},
      ),
      PitItemRow(
        index: 4,
        title: rtl ? 'مستوى زيت الفرامل' : 'Brake fluid level',
        status: PitItemStatus.done,
        onTap: () {},
      ),
      PitItemRow(
        index: 5,
        title: rtl ? 'فرامل اليد' : 'Handbrake travel',
        status: PitItemStatus.pending,
        onTap: () {},
      ),
    ],
  );

  final sectionHeader = PitSectionHeader(
    title: rtl ? 'الفرامل والإطارات · ٣/٥' : 'Brakes & Tyres · 3/5',
    trailing: PitButton(
      label: rtl ? 'انتقل للتالي' : 'Jump to next',
      variant: PitButtonVariant.text,
      onPressed: () {},
    ),
  );

  final primaryAction = PitButton(
    label: rtl ? 'افتح التالي · خطوط الفرامل' : 'Open next · Brake lines and hoses',
    expand: true,
    onPressed: () {},
  );

  final header = PitJobHeader(
    leading: PitIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () {}),
    vehicle: 'Toyota Land Cruiser 2023',
    plate: 'AUD-354626',
    compactMeta: rtl ? '١٢ من ٣٠' : '12 of 30',
    meta: rtl ? 'JOB-10485 · ١٢ من ٣٠' : 'JOB-10485 · 12 of 30',
    trailingAction: PitButton(
      label: rtl ? 'الملخص' : 'Summary',
      variant: PitButtonVariant.text,
      onPressed: () {},
    ),
  );

  if (!wide) {
    return Column(
      children: [
        header,
        Padding(
          padding: EdgeInsetsDirectional.symmetric(horizontal: pit.space.s16, vertical: pit.space.s8),
          child: const PitMiniProgress(done: 12, total: 30),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.fromSTEB(
              pit.space.s16,
              0,
              pit.space.s16,
              pit.sizes.bottomBar + pit.space.s16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var r = 0; r < 3; r++) ...[
                  Row(
                    children: [
                      Expanded(child: sections[r * 2]),
                      SizedBox(width: pit.space.s12),
                      Expanded(child: sections[r * 2 + 1]),
                    ],
                  ),
                  if (r < 2) SizedBox(height: pit.space.s12),
                ],
                SizedBox(height: pit.space.s16),
                sectionHeader,
                SizedBox(height: pit.space.s8),
                itemRows,
                SizedBox(height: pit.space.s16),
              ],
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: EdgeInsetsDirectional.all(pit.space.s16),
          decoration: BoxDecoration(
            color: pit.colors.surface,
            border: Border(top: BorderSide(color: pit.colors.border)),
          ),
          child: primaryAction,
        ),
      ],
    );
  }

  return Column(
    children: [
      header,
      Expanded(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: PitTokens.widthBoard),
            child: Padding(
              padding: EdgeInsetsDirectional.symmetric(vertical: pit.space.s24),
              child: Column(
                children: [
                  const PitMiniProgress(done: 12, total: 30),
                  SizedBox(height: pit.space.s20),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          key: const Key('job_sections_pane'),
                          width: 400,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var r = 0; r < 3; r++) ...[
                                Row(
                                  children: [
                                    Expanded(child: sections[r * 2]),
                                    SizedBox(width: pit.space.s12),
                                    Expanded(child: sections[r * 2 + 1]),
                                  ],
                                ),
                                if (r < 2) SizedBox(height: pit.space.s12),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(width: pit.space.s32),
                        Expanded(
                          key: const Key('job_items_pane'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              sectionHeader,
                              SizedBox(height: pit.space.s12),
                              Expanded(
                                child: SingleChildScrollView(child: itemRows),
                              ),
                              SizedBox(height: pit.space.s16),
                              primaryAction,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

Widget _itemSheetOverlay(
  BuildContext context, {
  required bool wide,
  required bool rtl,
  ScrollController? scrollController,
}) {
  final pit = context.pit;
  final locationCtrl = TextEditingController(text: 'Front left wheel well');
  final valCtrl = TextEditingController(text: '2.1');
  final unitCtrl = TextEditingController(text: 'mm');
  final notesCtrl = TextEditingController();

  Widget sevChip(String label, bool selected) {
    return Expanded(
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: selected ? pit.colors.accentSubtle : pit.colors.surface,
          borderRadius: BorderRadius.circular(pit.radius.control),
          border: Border.all(
            color: selected ? pit.colors.ink : pit.colors.borderStrong,
            width: selected ? PitTokens.focusRingWidth : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected) ...[
              Icon(Icons.check, size: pit.space.s16, color: pit.colors.ink),
              SizedBox(width: pit.space.s4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: pit.type.bodySm.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget evTile(String label, IconData icon) {
    return Container(
      width: 80,
      constraints: const BoxConstraints(minHeight: 84),
      padding: EdgeInsetsDirectional.all(pit.space.s8),
      decoration: BoxDecoration(
        color: pit.colors.surface,
        borderRadius: BorderRadius.circular(pit.radius.control),
        border: Border.all(color: pit.colors.borderStrong),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: pit.space.s20, color: pit.colors.ink2),
          SizedBox(height: pit.space.s4),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            style: pit.type.meta.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: pit.colors.ink2,
            ),
          ),
        ],
      ),
    );
  }

  Widget photoThumbTile(String markLabel) {
    return SizedBox(
      width: 80,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: pit.colors.inverse,
              borderRadius: BorderRadius.circular(pit.radius.control),
              border: Border.all(color: pit.colors.borderStrong),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(Icons.directions_car_filled, size: 32, color: pit.colors.surfaceSunken),
                PositionedDirectional(
                  bottom: 4,
                  child: Container(
                    padding: EdgeInsetsDirectional.symmetric(
                      horizontal: pit.space.s8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: pit.colors.surface,
                      borderRadius: BorderRadius.circular(pit.radius.pill),
                    ),
                    child: Text(
                      markLabel,
                      style: pit.type.meta.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: pit.colors.accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  return Stack(
    children: [
      _jobBoard(context, wide: wide, rtl: rtl),
      PitDecisionSheet(
        scrollController: scrollController,
        eyebrow: rtl ? 'البند ١٥ من ٣٠' : 'ITEM 15 OF 30',
        title: rtl ? 'خطوط وخراطيم الفرامل' : 'Brake lines and hoses',
        onClose: () {},
        footer: Row(
          children: [
            PitButton(label: rtl ? 'تخطي' : 'Skip', variant: PitButtonVariant.text, onPressed: () {}),
            SizedBox(width: pit.space.s12),
            Expanded(
              child: PitButton(
                label: rtl ? 'حفظ والتالي' : 'Save & next',
                expand: true,
                onPressed: () {},
              ),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rtl
                  ? 'افحص التشققات أو التسرب أو الاحتكاك.'
                  : 'Inspect for cracking, leaks, or chafing along mounts.',
              style: pit.type.body.copyWith(color: pit.colors.ink2),
            ),
            SizedBox(height: pit.space.s8),
            PitPill(label: rtl ? 'حرج للسلامة' : 'Safety critical', tone: PitTone.critical),
            SizedBox(height: pit.space.s16),
            PitList(
              children: [
                PitRow(
                  minHeight: PitTokens.agendaRowHeight,
                  title: Text(rtl ? 'لا توجد مشكلة' : 'No issue observed', style: pit.type.title),
                  onTap: () {},
                ),
                PitRow(
                  minHeight: PitTokens.agendaRowHeight,
                  title: Text(rtl ? 'يحتاج انتباه' : 'Attention recommended', style: pit.type.title),
                  onTap: () {},
                ),
                PitRow(
                  minHeight: PitTokens.agendaRowHeight,
                  selected: true,
                  title: Text(rtl ? 'تم رصد عطل' : 'Defect found', style: pit.type.title),
                  trailing: PitPill(label: rtl ? 'كبير' : 'Major', tone: PitTone.danger, dense: true),
                  onTap: () {},
                ),
                PitRow(
                  title: Text(rtl ? 'خيارات إضافية' : 'More options', style: pit.type.bodySm),
                  trailing: Icon(Icons.expand_more, size: pit.space.s20, color: pit.colors.ink2),
                  onTap: () {},
                ),
              ],
            ),
            SizedBox(height: pit.space.s20),
            PitSectionHeader(title: rtl ? 'تفاصيل العطل' : 'Issue details'),
            SizedBox(height: pit.space.s12),
            Row(
              children: [
                sevChip(rtl ? 'طفيف' : 'Minor', false),
                SizedBox(width: pit.space.s8),
                sevChip(rtl ? 'كبير' : 'Major', true),
                SizedBox(width: pit.space.s8),
                sevChip(rtl ? 'حرج' : 'Safety critical', false),
              ],
            ),
            SizedBox(height: pit.space.s12),
            PitField(label: rtl ? 'الموقع' : 'Location', controller: locationCtrl),
            SizedBox(height: pit.space.s12),
            Row(
              children: [
                Expanded(
                  flex: 6,
                  child: PitField(label: rtl ? 'القياس' : 'Measurement', controller: valCtrl),
                ),
                SizedBox(width: pit.space.s12),
                Expanded(
                  flex: 4,
                  child: PitField(label: rtl ? 'الوحدة' : 'Unit', controller: unitCtrl),
                ),
              ],
            ),
            SizedBox(height: pit.space.s20),
            PitSectionHeader(
              key: const Key('sheet_evidence_header'),
              title: rtl ? 'الصور والفيديو' : 'Photos & video',
              meta: rtl ? '١ من ٢ مطلوب' : '1 of 2 required',
            ),
            SizedBox(height: pit.space.s12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                photoThumbTile(rtl ? 'تحديد' : 'Mark'),
                SizedBox(width: pit.space.s8),
                evTile(rtl ? 'إضافة صورة' : 'Add photo', Icons.camera_alt_outlined),
                SizedBox(width: pit.space.s8),
                evTile(rtl ? 'إضافة فيديو' : 'Add video', Icons.videocam_outlined),
              ],
            ),
            SizedBox(height: pit.space.s12),
            PitNote(
              message: rtl
                  ? 'مطلوب صورة إضافية واحدة على الأقل قبل المتابعة.'
                  : 'At least 1 more photo is required before continuing.',
              tone: PitTone.warning,
            ),
            SizedBox(height: pit.space.s16),
            PitField(
              label: rtl ? 'ملاحظات الفني' : 'Technician notes',
              controller: notesCtrl,
              hint: rtl ? 'أضف تفاصيل العطل...' : 'Add defect details...',
            ),
          ],
        ),
      ),
    ],
  );
}

void main() {
  testWidgets('style_tile_390', (tester) async {
    await _pumpProof(tester, width: 390, height: 844, child: const Builder(builder: _styleTile));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/style_tile_390.png'));
  });

  testWidgets('style_tile_1440', (tester) async {
    await _pumpProof(tester, width: 1440, height: 900, child: const Builder(builder: _styleTile));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/style_tile_1440.png'));
  });

  testWidgets('bay_home_390', (tester) async {
    await _pumpProof(
      tester,
      width: 390,
      height: 844,
      child: Builder(builder: (c) => _bayHome(c, wide: false, rtl: false)),
    );
    final dockTop = tester.getTopLeft(find.byKey(const Key('proof_dock'))).dy;
    expect(tester.getTopLeft(find.byKey(const Key('bay_tile_1'))).dy, lessThan(dockTop));
    expect(tester.getTopLeft(find.byKey(const Key('bay_tile_2'))).dy, lessThan(dockTop));
    expect(find.text('3 to start · 1 in progress · 1 done'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/bay_home_390.png'));
  });

  testWidgets('bay_home_1440', (tester) async {
    await _pumpProof(
      tester,
      width: 1440,
      height: 900,
      child: Builder(builder: (c) => _bayHome(c, wide: true, rtl: false)),
    );
    expect(tester.getSize(find.byKey(const Key('bay_live_tile'))).width, lessThanOrEqualTo(720.0));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/bay_home_1440.png'));
  });

  testWidgets('bay_home_390_rtl', (tester) async {
    await _pumpProof(
      tester,
      width: 390,
      height: 844,
      rtl: true,
      child: Builder(builder: (c) => _bayHome(c, wide: false, rtl: true)),
    );
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/bay_home_390_rtl.png'));
  });

  testWidgets('job_board_390', (tester) async {
    await _pumpProof(
      tester,
      width: 390,
      height: 844,
      child: Builder(builder: (c) => _jobBoard(c, wide: false, rtl: false)),
    );
    expect(find.byType(PitSectionTile), findsNWidgets(6));
    expect(tester.getTopLeft(find.byKey(const Key('job_item_3'))).dy, lessThan(844.0 - 80));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/job_board_390.png'));
  });

  testWidgets('job_board_1440', (tester) async {
    await _pumpProof(
      tester,
      width: 1440,
      height: 900,
      child: Builder(builder: (c) => _jobBoard(c, wide: true, rtl: false)),
    );
    expect(tester.getSize(find.byKey(const Key('job_sections_pane'))).width, equals(400.0));
    expect(tester.getSize(find.byKey(const Key('job_items_pane'))).width, equals(688.0));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/job_board_1440.png'));
  });

  testWidgets('job_board_390_rtl', (tester) async {
    await _pumpProof(
      tester,
      width: 390,
      height: 844,
      rtl: true,
      child: Builder(builder: (c) => _jobBoard(c, wide: false, rtl: true)),
    );
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/job_board_390_rtl.png'));
  });

  testWidgets('item_sheet_390', (tester) async {
    await _pumpProof(
      tester,
      width: 390,
      height: 844,
      child: Builder(builder: (c) => _itemSheetOverlay(c, wide: false, rtl: false)),
    );
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/item_sheet_390.png'));
  });

  testWidgets('item_sheet_390_scrolled', (tester) async {
    final scrollCtrl = ScrollController();
    addTearDown(scrollCtrl.dispose);
    await _pumpProof(
      tester,
      width: 390,
      height: 844,
      child: Builder(
        builder: (c) => _itemSheetOverlay(
          c,
          wide: false,
          rtl: false,
          scrollController: scrollCtrl,
        ),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('sheet_evidence_header')));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/item_sheet_390_scrolled.png'));
  });

  testWidgets('item_sheet_1440', (tester) async {
    await _pumpProof(
      tester,
      width: 1440,
      height: 900,
      child: Builder(builder: (c) => _itemSheetOverlay(c, wide: true, rtl: false)),
    );
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/item_sheet_1440.png'));
  });

  testWidgets('item_sheet_390_rtl', (tester) async {
    await _pumpProof(
      tester,
      width: 390,
      height: 844,
      rtl: true,
      child: Builder(builder: (c) => _itemSheetOverlay(c, wide: false, rtl: true)),
    );
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/item_sheet_390_rtl.png'));
  });
}
