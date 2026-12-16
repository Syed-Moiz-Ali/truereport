import 'package:domain/src/auth_scope.dart';
import 'package:domain/src/membership.dart';
import 'package:domain/src/organisation_membership.dart';
import 'package:domain/src/platform_sub_role.dart';
import 'package:domain/src/role.dart';
import 'package:domain/src/user.dart';

class Session {
  const Session({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
    required this.memberships,
    this.organisations = const <OrganisationMembership>[],
    this.activeOrganisationId,
    this.activeWorkshopId,
    this.scope,
  });

  final String accessToken;
  final String refreshToken;
  final User user;
  final List<Membership> memberships;

  /// M1-02 additive org memberships (empty on old payloads).
  final List<OrganisationMembership> organisations;

  /// M1-02 additive active selection (null on old payloads).
  final String? activeOrganisationId;
  final String? activeWorkshopId;

  /// Explicit scope when the server sent one (null on old payloads);
  /// see [effectiveScope] for the derived value.
  final AuthScope? scope;

  /// The scope this session actually operates under: the explicit
  /// server-sent value when present, otherwise derived the old-shape
  /// way (platform admins are PLATFORM, everyone else WORKSHOP).
  AuthScope get effectiveScope =>
      scope ?? (user.platformAdmin ? AuthScope.platform : AuthScope.workshop);

  /// Active-scope role (M1-02): platform admins short-circuit; else the
  /// role of the *active* branch membership, else the active-org
  /// membership role, else — old payloads without active ids — the
  /// highest-privilege branch membership (pre-M1 behaviour, pinned).
  /// This fixes W-G3 by construction: [role] and [workshopId] now
  /// describe the same active branch whenever one is selected.
  Role get role {
    if (user.platformAdmin) {
      return Role.platformAdmin;
    }
    final activeWorkshop = activeWorkshopId;
    if (activeWorkshop != null) {
      for (final membership in memberships) {
        if (membership.workshopId == activeWorkshop) {
          return membership.role;
        }
      }
    }
    final activeOrg = activeOrganisationId;
    if (activeOrg != null) {
      for (final organisation in organisations) {
        if (organisation.id == activeOrg) {
          return organisation.role;
        }
      }
    }
    var best = Role.leastPrivilege;
    for (final membership in memberships) {
      if (membership.role.privilege > best.privilege) {
        best = membership.role;
      }
    }
    return best;
  }

  /// The active branch when one is selected; otherwise the first
  /// membership (pre-M1 behaviour for old payloads).
  String? get workshopId =>
      activeWorkshopId ??
      (memberships.isEmpty ? null : memberships.first.workshopId);

  /// Platform console sub-role from the access-token role claim (M2-04).
  ///
  /// Null for non-platform sessions and for tokens the client cannot read;
  /// callers must treat null as least privilege, never as OWNER.
  PlatformSubRole? get platformSubRole =>
      user.platformAdmin ? PlatformSubRole.fromAccessToken(accessToken) : null;

  factory Session.fromJson(Map<String, dynamic> json) => Session(
    accessToken: json['accessToken'] as String,
    refreshToken: json['refreshToken'] as String,
    user: User.fromJson(json['user'] as Map<String, dynamic>),
    memberships: (json['memberships'] as List<dynamic>? ?? <dynamic>[])
        .map((item) => Membership.fromJson(item as Map<String, dynamic>))
        .toList(growable: false),
    organisations: (json['organisations'] as List<dynamic>? ?? <dynamic>[])
        .map(
          (item) =>
              OrganisationMembership.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false),
    activeOrganisationId: json['activeOrganisationId'] as String?,
    activeWorkshopId: json['activeWorkshopId'] as String?,
    scope: AuthScope.tryFromApi(json['scope'] as String?),
  );
}
