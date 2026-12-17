import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseTenantSlug with a configured apex', () {
    const apex = 'truereport.com';

    test('apex and reserved hosts carry no tenant', () {
      expect(parseTenantSlug('truereport.com', apexDomain: apex), isNull);
      expect(parseTenantSlug('www.truereport.com', apexDomain: apex), isNull);
      expect(parseTenantSlug('api.truereport.com', apexDomain: apex), isNull);
    });

    test('one label before the apex is the slug', () {
      expect(parseTenantSlug('gulf.truereport.com', apexDomain: apex), 'gulf');
    });

    test('normalises case, port and a trailing FQDN dot', () {
      expect(
        parseTenantSlug('  Gulf.TrueReport.COM:8143  ', apexDomain: apex),
        'gulf',
      );
      expect(parseTenantSlug('gulf.truereport.com.', apexDomain: apex), 'gulf');
      expect(
        parseTenantSlug('gulf.truereport.com', apexDomain: '.TrueReport.com.'),
        'gulf',
      );
    });

    test('multi-level hosts are not tenant hosts (wildcard is one label)', () {
      expect(parseTenantSlug('a.b.truereport.com', apexDomain: apex), isNull);
      expect(
        parseTenantSlug('www.gulf.truereport.com', apexDomain: apex),
        isNull,
      );
    });

    test('a multi-label apex still matches by suffix', () {
      expect(
        parseTenantSlug(
          'gulf.truereport.co.uk',
          apexDomain: 'truereport.co.uk',
        ),
        'gulf',
      );
    });

    test('a foreign host never yields a slug', () {
      expect(parseTenantSlug('gulf.evil.com', apexDomain: apex), isNull);
      expect(
        parseTenantSlug('truereport.com.evil.com', apexDomain: apex),
        isNull,
      );
    });
  });

  group('parseTenantSlug without an apex (heuristic)', () {
    test('three or more labels resolve the first label', () {
      expect(parseTenantSlug('gulf.example.com'), 'gulf');
      expect(parseTenantSlug('a.b.example.com'), 'a');
    });

    test('two labels are the platform host', () {
      expect(parseTenantSlug('example.com'), isNull);
    });

    test('reserved and numeric labels are never tenants', () {
      expect(parseTenantSlug('www.example.com'), isNull);
      expect(parseTenantSlug('api.example.com'), isNull);
      expect(parseTenantSlug('10.0.0.1.nip.io'), isNull);
    });
  });

  test('local hosts and IP literals are never tenants', () {
    for (final host in <String>[
      '',
      '   ',
      'localhost',
      'localhost:8145',
      '127.0.0.1',
      '127.0.0.1:8080',
      '[::1]:8080',
      '::1',
      'dev-machine.local:5000',
    ]) {
      expect(parseTenantSlug(host), isNull, reason: host);
      expect(
        parseTenantSlug(host, apexDomain: 'truereport.com'),
        isNull,
        reason: host,
      );
    }
  });
}
