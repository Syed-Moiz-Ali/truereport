import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    user: User(
      id: 'ws-admin-1',
      email: 'workshop@truereport.test',
      displayName: 'Workshop Admin',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-1',
        workshopName: 'QA Workshop',
        role: Role.workshopAdmin,
      ),
    ],
  );
}

void main() {
  test('every dock tab resolves to its own route', () {
    final container = ProviderContainer(
      overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
    );
    addTearDown(container.dispose);
    final router = container.read(adminRouterProvider);

    for (final section in WorkshopSection.values) {
      final match = router.configuration.findMatch(Uri.parse(section.location));
      expect(match.isError, isFalse, reason: section.location);
      expect(match.matches.last.matchedLocation, section.location);
    }
  });

  test('an unknown workshop section is not matched', () {
    final container = ProviderContainer(
      overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
    );
    addTearDown(container.dispose);
    final router = container.read(adminRouterProvider);

    final match = router.configuration.findMatch(
      Uri.parse('/workshop/no-such-section'),
    );
    expect(match.isError, isTrue);
  });

  test('slug parsing falls back to Overview', () {
    expect(WorkshopSection.fromSlug('jobs'), WorkshopSection.jobs);
    expect(WorkshopSection.fromSlug('settings'), WorkshopSection.settings);
    expect(WorkshopSection.fromSlug(null), WorkshopSection.overview);
    expect(WorkshopSection.fromSlug('nope'), WorkshopSection.overview);
  });
}
