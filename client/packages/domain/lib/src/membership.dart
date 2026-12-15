import 'package:domain/src/role.dart';

class Membership {
  const Membership({
    required this.workshopId,
    required this.workshopName,
    required this.role,
    this.organisationId,
    this.organisationName,
  });

  final String workshopId;
  final String workshopName;
  final Role role;

  /// M1-02 additive (server /auth/me MembershipDto): the branch's
  /// organisation when the server sends it; null on old payloads.
  final String? organisationId;
  final String? organisationName;

  factory Membership.fromJson(Map<String, dynamic> json) => Membership(
    workshopId: json['workshopId'] as String,
    workshopName: json['workshopName'] as String,
    role: Role.fromApi(json['role'] as String?),
    organisationId: json['organisationId'] as String?,
    organisationName: json['organisationName'] as String?,
  );
}
