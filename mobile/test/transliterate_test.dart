import 'package:chit_fund_mobile/transliterate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('common names', () {
    for (final n in ['selva', 'Test Murugan', 'Lakshmi', 'Senthil', 'Ganga', 'Muthu', 'Nandhini', 'Suresh',
        'Kumar', 'Sri Devi', 'Karthik', 'Priya', 'Azhagu', 'R. Kumar', 'Vijay', 'Anitha', 'Meena', 'Ramesh Babu']) {
      // ignore: avoid_print
      print('$n → ${toTamil(n)}');
    }
    expect(toTamil('selva'), 'செல்வா');
    expect(toTamil('Murugan'), 'முருகன்');
  });
}
