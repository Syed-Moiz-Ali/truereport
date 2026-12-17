import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/brand_document_title.dart';

void main() {
  test('unbranded and platform default keep the static web title', () {
    expect(brandDocumentTitle(null), isNull);
    expect(brandDocumentTitle(''), isNull);
    expect(brandDocumentTitle('   '), isNull);
    expect(brandDocumentTitle('TrueReport'), isNull);
  });

  test('a branded organisation names the browser tab', () {
    expect(
      brandDocumentTitle('Al Rashid Motors', productLabel: 'Workshop Admin'),
      'Al Rashid Motors · Workshop Admin',
    );
  });

  test('without a product label the brand stands alone', () {
    expect(brandDocumentTitle('Al Rashid Motors'), 'Al Rashid Motors');
  });
}
