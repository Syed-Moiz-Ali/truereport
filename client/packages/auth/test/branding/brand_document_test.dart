import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('brandDocumentTitle', () {
    test('nothing to apply keeps the static product title', () {
      expect(brandDocumentTitle(null), isNull);
      expect(brandDocumentTitle(''), isNull);
      expect(brandDocumentTitle('   '), isNull);
      expect(brandDocumentTitle('TrueReport'), isNull);
    });

    test('a branded organisation names the tab', () {
      expect(
        brandDocumentTitle('Al Rashid Motors', productLabel: 'Workshop Admin'),
        'Al Rashid Motors · Workshop Admin',
      );
      expect(brandDocumentTitle('Al Rashid Motors'), 'Al Rashid Motors');
    });
  });

  group('brandFaviconHref', () {
    test('no logo keeps the static favicon', () {
      expect(brandFaviconHref(null), isNull);
      expect(brandFaviconHref('   '), isNull);
    });

    test('a server path resolves against the API origin', () {
      expect(
        brandFaviconHref(
          '/api/v1/public/branding/logo?slug=gulf',
          apiBaseUrl: 'https://api.truereport.com',
        ),
        'https://api.truereport.com/api/v1/public/branding/logo?slug=gulf',
      );
    });

    test('an absolute logo URL and a missing origin pass through', () {
      const absolute = 'https://cdn.example.com/logo.png';
      expect(
        brandFaviconHref(absolute, apiBaseUrl: 'https://api.example.com'),
        absolute,
      );
      expect(
        brandFaviconHref('/api/v1/public/branding/logo?slug=gulf'),
        '/api/v1/public/branding/logo?slug=gulf',
      );
    });
  });
}
