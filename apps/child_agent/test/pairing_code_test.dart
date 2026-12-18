import 'package:child_agent/services/pairing_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeScannedPairingCode', () {
    test('accepts the parent app pairing code payload', () {
      expect(normalizeScannedPairingCode('GL-4829-ABCD'), 'GL-4829-ABCD');
    });

    test('normalises lowercase, spacing, and missing separators', () {
      expect(normalizeScannedPairingCode(' gl 4829 abcd '), 'GL-4829-ABCD');
      expect(normalizeScannedPairingCode('gl4829abcd'), 'GL-4829-ABCD');
      expect(
        normalizeScannedPairingCode('GL-4829-ABCD\n'),
        'GL-4829-ABCD',
      );
    });

    test('rejects non-pairing QR payloads', () {
      expect(normalizeScannedPairingCode(null), isNull);
      expect(normalizeScannedPairingCode(''), isNull);
      expect(normalizeScannedPairingCode('https://example.com'), isNull);
      expect(normalizeScannedPairingCode('GL-4829-ABC'), isNull);
      expect(normalizeScannedPairingCode('XX-4829-ABCD'), isNull);
    });
  });
}
