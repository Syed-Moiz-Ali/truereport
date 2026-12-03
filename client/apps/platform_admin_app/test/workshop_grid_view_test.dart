import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/workshops/atlas/workshop_grid_view.dart';
import 'package:platform_admin_app/src/platform_models.dart';

void main() {
  testWidgets('WorkshopGrid renders cards with staff counts, sync badge, and quick actions', (
    tester,
  ) async {
    var opened = false;
    var edited = false;
    var toggled = false;
    const workshop = HierarchyWorkshop(
      id: 'ws-1',
      name: 'Apex Motors Dubai',
      branchName: 'Al Quoz Branch',
      status: 'ACTIVE',
      memberCount: 5,
      admins: [
        PlatformAccount(
          userId: 'u-1',
          email: 'admin@apex.ae',
          emailMasked: 'a***@apex.ae',
          displayName: 'Tariq',
          role: 'WORKSHOP_ADMIN',
          status: 'ACTIVE',
          workshopId: 'ws-1',
          primary: true,
          invitationExpiresAt: null,
        ),
      ],
      technicians: [
        PlatformAccount(
          userId: 'u-2',
          email: 'tech1@apex.ae',
          emailMasked: 't***@apex.ae',
          displayName: 'Omar',
          role: 'TECHNICIAN',
          status: 'ACTIVE',
          workshopId: 'ws-1',
          primary: false,
          invitationExpiresAt: null,
        ),
        PlatformAccount(
          userId: 'u-3',
          email: 'tech2@apex.ae',
          emailMasked: 't***@apex.ae',
          displayName: 'Zaid',
          role: 'TECHNICIAN',
          status: 'ACTIVE',
          workshopId: 'ws-1',
          primary: false,
          invitationExpiresAt: null,
        ),
      ],
      pendingInvitations: [],
      autoSyncMasterCatalog: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              final strings = UiStrings.of(context);
              return Scaffold(
                body: SingleChildScrollView(
                  child: WorkshopGrid(
                    columns: 2,
                    workshops: const [workshop],
                    strings: strings,
                    onOpen: (_) => opened = true,
                    onEdit: (_) => edited = true,
                    onToggleStatus: (_) => toggled = true,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Apex Motors Dubai'), findsOneWidget);
    expect(find.text('Al Quoz Branch'), findsOneWidget);
    expect(find.text('1 admins'), findsOneWidget);
    expect(find.text('2 techs'), findsOneWidget);
    expect(find.text('Auto-sync'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    expect(edited, isTrue);

    await tester.tap(find.byIcon(Icons.pause_circle_outline_rounded));
    expect(toggled, isTrue);

    await tester.tap(find.text('Open'));
    expect(opened, isTrue);
  });
}
