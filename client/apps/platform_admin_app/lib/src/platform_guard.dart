import 'package:domain/domain.dart';

/// Pure route guard for the platform app (M1-01, closes P-G1), mirroring
/// the technician app's `technicianRedirect` shape so the three audited
/// cases can be pinned without booting the router.
String? platformRedirect({
  required bool loading,
  required Session? session,
  required String location,
}) {
  if (loading) {
    return null;
  }
  if (session == null) {
    return location == '/signin' ? null : '/signin';
  }
  if (session.role != Role.platformAdmin) {
    return location == '/unauthorized' ? null : '/unauthorized';
  }
  return location == '/signin' ? '/dashboard' : null;
}
