/// Global identity roles (M1-02). Declaration order is ascending
/// privilege; [privilege] is the explicit rank used for derivation.
/// Ordering rationale (spec §G hierarchy): platformAdmin sits above
/// the organisation, orgOwner > orgAdmin > areaManager >
/// workshopAdmin > technician. areaManager outranks workshopAdmin
/// because it is org-scoped (assigned branches across workshops),
/// while workshopAdmin is single-branch.
enum Role {
  technician('TECHNICIAN', 1),
  workshopAdmin('WORKSHOP_ADMIN', 2),
  areaManager('AREA_MANAGER', 3),
  orgAdmin('ORG_ADMIN', 4),
  orgOwner('ORG_OWNER', 5),
  platformAdmin('PLATFORM_ADMIN', 6);

  const Role(this.apiValue, this.privilege);

  final String apiValue;

  /// Explicit privilege rank (replaces the old ad-hoc map in Session).
  final int privilege;

  /// Deliberate least-privilege answer for an unrecognised API role.
  ///
  /// A role string this client does not know must never grant access, and it
  /// must never crash a sign-in either (that would lock out every user of a
  /// newer server build). So it degrades to the weakest role.
  static Role fromApi(String? value) {
    // M2-04: platform sub-roles (M2-01 server claims) are all the platform
    // console role; the sub-role itself is read from the JWT role claim
    // (PlatformSubRole). Legacy PLATFORM_ADMIN stays accepted.
    switch (value?.trim().toUpperCase()) {
      case 'PLATFORM_OWNER':
      case 'PLATFORM_BILLING':
      case 'PLATFORM_SUPPORT_RO':
      case 'PLATFORM_ADMIN':
        return platformAdmin;
    }
    for (final role in Role.values) {
      if (role.apiValue == value) {
        return role;
      }
    }
    return leastPrivilege;
  }

  static const Role leastPrivilege = Role.technician;

  /// Branch/platform admin surfaces as they existed before org roles.
  /// Deliberately NOT widened for orgOwner/orgAdmin/areaManager in M1-02:
  /// no guard consumes isAdmin for org roles yet (exact-match guards own
  /// admission until M1-06), so existing callers keep exact behaviour.
  bool get isAdmin => this == Role.workshopAdmin || this == Role.platformAdmin;
}
