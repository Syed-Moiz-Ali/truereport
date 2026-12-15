import 'package:domain/src/role.dart';

/// One organisation membership as served additively by /auth/me
/// (M1-02 client shape; the server fields land in M1-03). Parsing is
/// tolerant of both key spellings so either server shape works.
class OrganisationMembership {
  const OrganisationMembership({
    required this.id,
    required this.name,
    required this.role,
    this.slug,
  });

  final String id;
  final String name;
  final String? slug;
  final Role role;

  factory OrganisationMembership.fromJson(Map<String, dynamic> json) {
    return OrganisationMembership(
      id: (json['id'] ?? json['organisationId']) as String,
      name: (json['name'] ?? json['organisationName'] ?? '') as String,
      slug: json['slug'] as String?,
      role: Role.fromApi((json['role'] ?? json['orgRole']) as String?),
    );
  }
}
