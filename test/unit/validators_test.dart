import 'package:flutter_test/flutter_test.dart';
import 'package:afridicoaldealererp/core/utils/validators.dart';

void main() {
  group('Validators.validateEmail', () {
    test('returns error when email is null or empty', () {
      expect(Validators.validateEmail(null), 'Enter your email address');
      expect(Validators.validateEmail(''), 'Enter your email address');
      expect(Validators.validateEmail('   '), 'Enter your email address');
    });

    test('returns error when email format is invalid', () {
      expect(
        Validators.validateEmail('invalid'),
        'Enter a valid email address',
      );
      expect(Validators.validateEmail('user@'), 'Enter a valid email address');
      expect(
        Validators.validateEmail('@domain.com'),
        'Enter a valid email address',
      );
      expect(
        Validators.validateEmail('user@domain'),
        'Enter a valid email address',
      );
      expect(
        Validators.validateEmail('user@.com'),
        'Enter a valid email address',
      );
      expect(
        Validators.validateEmail('user spaces@domain.com'),
        'Enter a valid email address',
      );
    });

    test('returns null when email format is valid', () {
      expect(Validators.validateEmail('dealer@afridicoal.com'), isNull);
      expect(Validators.validateEmail('  dealer@afridicoal.com  '), isNull);
      expect(Validators.validateEmail('first.last@domain.co.uk'), isNull);
      expect(Validators.validateEmail('user+tag@domain.pk'), isNull);
    });

    test('isValidEmail returns true only for valid email formats', () {
      expect(Validators.isValidEmail(''), isFalse);
      expect(Validators.isValidEmail('test'), isFalse);
      expect(Validators.isValidEmail('admin@coaldealers.com'), isTrue);
    });
  });
}
