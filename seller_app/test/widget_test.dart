import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/api.dart';

void main() {
  test('rupees formats Indian grouping', () {
    expect(rupees(79900), '₹799');
    expect(rupees(12345600), '₹1,23,456');
    expect(rupees(129950), '₹1,299.50');
    expect(rupees(5), '₹0.05');
  });
  test('parseRupees', () {
    expect(parseRupees('1299'), 129900);
    expect(parseRupees('1,299.5'), 129950);
    expect(parseRupees('12.345'), null);
    expect(parseRupees('-5'), null);
    expect(parseRupees(''), null);
  });
}
