/// FULLTEST S4 (platform): direct widget contract for the four components in
/// platform_shell.dart (previously 0% covered because the shell shots render
/// the router output, not these widgets directly).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/components/platform_shell.dart';
import 'package:platform_admin_app/src/platform_theme.dart';

Widget _host(Widget child, {Size size = const Size(1280, 900)}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(width: size.width, height: size.height, child: child),
    ),
  );
}

void main() {
  testWidgets('PlatformPage renders body without footer', (tester) async {
    await tester.pumpWidget(
      _host(const PlatformPage(child: Text('body-content'))),
    );
    expect(find.text('body-content'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('PlatformPage with footer keeps both visible', (tester) async {
    await tester.pumpWidget(
      _host(
        const PlatformPage(
          footer: Text('footer-actions'),
          child: Text('body-content'),
        ),
      ),
    );
    expect(find.text('body-content'), findsOneWidget);
    expect(find.text('footer-actions'), findsOneWidget);
  });

  testWidgets('PlatformPage custom padding is respected', (tester) async {
    await tester.pumpWidget(
      _host(
        const PlatformPage(padding: EdgeInsets.all(7), child: Text('padded')),
      ),
    );
    final scroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scroll.padding, const EdgeInsets.all(7));
  });

  testWidgets('PlatformPage compact breakpoint under 700', (tester) async {
    await tester.pumpWidget(
      _host(
        const PlatformPage(child: Text('compact')),
        size: const Size(390, 800),
      ),
    );
    final scroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scroll.padding, const EdgeInsets.fromLTRB(16, 16, 16, 36));
  });

  testWidgets(
    'PlatformPageHeader wide layout shows leading, subtitle, actions',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const PlatformPageHeader(
            title: 'Workshops',
            subtitle: 'All workshops',
            leading: Icon(Icons.store),
            actions: [Text('action-1'), Text('action-2')],
          ),
        ),
      );
      expect(find.text('Workshops'), findsOneWidget);
      expect(find.text('All workshops'), findsOneWidget);
      expect(find.byIcon(Icons.store), findsOneWidget);
      expect(find.text('action-1'), findsOneWidget);
      expect(find.text('action-2'), findsOneWidget);
    },
  );

  testWidgets('PlatformPageHeader compact stacks actions under the title', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const PlatformPageHeader(
          title: 'Workshops',
          actions: [Text('action-1')],
        ),
        size: const Size(390, 800),
      ),
    );
    expect(find.text('Workshops'), findsOneWidget);
    expect(find.text('action-1'), findsOneWidget);
    expect(find.byType(Wrap), findsOneWidget);
  });

  testWidgets(
    'PlatformPageHeader hides subtitle when empty and tolerates no actions',
    (tester) async {
      await tester.pumpWidget(
        _host(const PlatformPageHeader(title: 'Only title', subtitle: '')),
      );
      expect(find.text('Only title'), findsOneWidget);
      expect(find.text(''), findsNothing);
      expect(find.byType(Wrap), findsNothing);
    },
  );

  testWidgets('PlatformSectionCard applies padding and rounded border', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const PlatformSectionCard(child: Text('card-body'))),
    );
    expect(find.text('card-body'), findsOneWidget);
    final container = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('card-body'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(container.padding, const EdgeInsets.all(18));
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(16));
  });

  testWidgets('PlatformSectionCard default child renders in a shell page', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const PlatformPage(
          child: Column(
            children: [
              PlatformPageHeader(title: 'Health'),
              PlatformSectionCard(child: Text('section')),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Health'), findsOneWidget);
    expect(find.text('section'), findsOneWidget);
  });
}
