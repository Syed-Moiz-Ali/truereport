/// Active authorisation scope carried by a session (M1-02, spec §C):
/// PLATFORM (oid/wid null), ORG (oid set, wid null), WORKSHOP (oid+wid).
enum AuthScope {
  platform('PLATFORM'),
  org('ORG'),
  workshop('WORKSHOP');

  const AuthScope(this.apiValue);

  final String apiValue;

  static AuthScope? tryFromApi(String? value) {
    for (final scope in AuthScope.values) {
      if (scope.apiValue == value) {
        return scope;
      }
    }
    return null;
  }

  /// Least-privilege fallback: an unknown/missing scope is treated as
  /// the narrowest (WORKSHOP) scope, never a broader one.
  static AuthScope fromApi(String? value) =>
      tryFromApi(value) ?? AuthScope.workshop;
}
