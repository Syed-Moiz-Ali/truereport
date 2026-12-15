import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(AppEnv.debugReset);

  test('release guard throws for prod env pointing at localhost', () {
    AppEnv.debugOverride(baseUrl: 'http://localhost:8080', environment: 'prod');
    expect(AppEnv.assertConfiguredForRelease, throwsStateError);
  });

  test('release guard throws for prod env pointing at 127.0.0.1', () {
    AppEnv.debugOverride(baseUrl: 'http://127.0.0.1:8080', environment: 'prod');
    expect(AppEnv.assertConfiguredForRelease, throwsStateError);
  });

  test('release guard allows prod env with a real https backend', () {
    AppEnv.debugOverride(
      baseUrl: 'https://api.example.com',
      environment: 'prod',
    );
    expect(AppEnv.assertConfiguredForRelease, returnsNormally);
  });

  test('release guard allows dev env on localhost (debug builds)', () {
    AppEnv.debugOverride(baseUrl: 'http://localhost:8080', environment: 'dev');
    expect(AppEnv.assertConfiguredForRelease, returnsNormally);
  });
}
