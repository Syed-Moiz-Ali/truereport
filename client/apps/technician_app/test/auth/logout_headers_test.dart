/// Logout must carry the bearer token so the server actually revokes the
/// session. (Headed QA-E4 found the revoke always 401'd: logout was listed
/// as an anonymous path, which strips the token and leaves the refresh
/// token live server-side after "sign out".)
library;

import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiClient.isAnonymousPath', () {
    test('logout is authenticated so revocation works', () {
      expect(ApiClient.isAnonymousPath('/api/v1/auth/logout'), isFalse);
    });

    test('permitAll routes stay anonymous', () {
      expect(ApiClient.isAnonymousPath('/api/v1/auth/login'), isTrue);
      expect(ApiClient.isAnonymousPath('/api/v1/auth/refresh'), isTrue);
      expect(ApiClient.isAnonymousPath('/api/v1/auth/2fa/verify'), isTrue);
      expect(
        ApiClient.isAnonymousPath('/api/v1/i18n/ui-messages/x/bundle'),
        isTrue,
      );
      expect(ApiClient.isAnonymousPath('/r/abc'), isTrue);
      expect(ApiClient.isAnonymousPath('/report/abc'), isTrue);
    });

    test('authenticated API routes are not anonymous', () {
      expect(ApiClient.isAnonymousPath('/api/v1/workshop/jobs'), isFalse);
      expect(ApiClient.isAnonymousPath('/api/v1/technician/jobs'), isFalse);
      expect(ApiClient.isAnonymousPath('/api/v1/auth/logout?x=1'), isFalse);
    });
  });
}
