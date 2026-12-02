import 'package:flutter_test/flutter_test.dart';
import 'package:nirbhay/data/regional_helplines_data.dart';

void main() {
  group('RegionalHelplinesData', () {
    test('resolves states and major cities to canonical regions', () {
      expect(
        RegionalHelplinesData.resolveRegion(state: 'Gujarat', city: 'Vadodara'),
        'Gujarat',
      );
      expect(
        RegionalHelplinesData.resolveRegion(city: 'New Delhi'),
        'Delhi NCR',
      );
      expect(
        RegionalHelplinesData.resolveRegion(city: 'Mumbai', state: 'Maharashtra'),
        'Maharashtra',
      );
      expect(
        RegionalHelplinesData.resolveRegion(city: 'Bengaluru'),
        'Karnataka',
      );
      expect(
        RegionalHelplinesData.resolveRegion(state: 'Uttar Pradesh'),
        'Uttar Pradesh',
      );
      expect(RegionalHelplinesData.resolveRegion(state: '', city: ''), isNull);
    });

    test('returns state-specific and fallback helplines', () {
      final gujarat = RegionalHelplinesData.getHelplinesForRegion('Gujarat');
      expect(gujarat.any((h) => h.number == '181'), isTrue);
      expect(gujarat.any((h) => h.number == '108'), isTrue);

      final up = RegionalHelplinesData.getHelplinesForRegion('Uttar Pradesh');
      expect(up.any((h) => h.number == '1090'), isTrue);

      final goa = RegionalHelplinesData.getHelplinesForRegion('Goa');
      expect(goa.any((h) => h.title.contains('Goa')), isTrue);

      final national = RegionalHelplinesData.getHelplinesForRegion(
        'All India (National)',
      );
      expect(national.any((h) => h.number == '112'), isTrue);
    });
  });
}
