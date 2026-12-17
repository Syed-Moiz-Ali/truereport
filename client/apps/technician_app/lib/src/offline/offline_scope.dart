import 'package:domain/domain.dart';

/// M1-11: the tenant identity every offline row belongs to.
///
/// Rows are written with the signed-in technician's active
/// (organisationId, workshopId, userId); reads and writes filter by the
/// active scope, so a branch or organisation change can never surface
/// another branch's jobs, assessments, evidence, conflicts or queue rows.
class OfflineScope {
  const OfflineScope({
    required this.organisationId,
    required this.workshopId,
    required this.userId,
  });

  final String organisationId;
  final String workshopId;
  final String userId;

  /// Account identity (organisation + user). A change here is an account
  /// change and wipes account data; a mere branch switch only changes
  /// [workshopId] and never wipes (founder decision 2026-12-16).
  String get accountKey => '$organisationId|$userId';

  /// The signed-in technician's scope, or null when signed out or the
  /// session carries no branch/user (nothing to bind or query).
  static OfflineScope? fromSession(Session? session) {
    if (session == null) return null;
    final workshopId = session.workshopId;
    final userId = session.user.id;
    if (workshopId == null || workshopId.isEmpty || userId.isEmpty) {
      return null;
    }
    String? organisationId = session.activeOrganisationId;
    for (final membership in session.memberships) {
      if (membership.workshopId == workshopId) {
        organisationId ??= membership.organisationId;
        break;
      }
    }
    return OfflineScope(
      organisationId: organisationId ?? '',
      workshopId: workshopId,
      userId: userId,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is OfflineScope &&
      other.organisationId == organisationId &&
      other.workshopId == workshopId &&
      other.userId == userId;

  @override
  int get hashCode => Object.hash(organisationId, workshopId, userId);

  @override
  String toString() =>
      'OfflineScope(org: $organisationId, workshop: $workshopId, user: $userId)';
}
