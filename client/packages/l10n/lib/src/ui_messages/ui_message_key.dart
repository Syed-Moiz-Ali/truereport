/// The three clients that consume bundled UI strings.
///
/// Moved here from the deleted remote API (L5-01): the client ids still key
/// the per-app bundled locale and the generated bridge sections.
abstract final class UiMessageClients {
  static const String platformAdmin = 'platform_admin';
  static const String workshopAdmin = 'workshop_admin';
  static const String technician = 'technician';

  static const List<String> all = <String>[
    platformAdmin,
    workshopAdmin,
    technician,
  ];

  static bool isKnown(String client) => all.contains(client);

  /// Namespaces a client bundle can contain: shared `common` plus the client.
  static List<String> namespacesFor(String client) => <String>[
    'common',
    client,
  ];
}

final class UiMessageKey {
  const UiMessageKey(this.namespace, this.key);

  const UiMessageKey.common(this.key) : namespace = 'common';

  const UiMessageKey.platformAdmin(this.key) : namespace = 'platform_admin';

  const UiMessageKey.workshopAdmin(this.key) : namespace = 'workshop_admin';

  const UiMessageKey.technician(this.key) : namespace = 'technician';

  final String namespace;

  final String key;

  String get qualified => '$namespace.$key';

  @override
  bool operator ==(Object other) =>
      other is UiMessageKey && other.namespace == namespace && other.key == key;

  @override
  int get hashCode => Object.hash(namespace, key);

  @override
  String toString() => qualified;
}
