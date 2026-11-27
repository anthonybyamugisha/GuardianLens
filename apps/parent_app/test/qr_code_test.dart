import 'package:flutter_test/flutter_test.dart';
import 'package:parent_app/widgets/qr_code.dart';

void main() {
  test('encodes a pairing code as a version 1 QR matrix', () {
    final matrix = QrCode.matrix('GL-ABCD-EFGH');

    expect(matrix.length, QrCode.size);
    expect(matrix.every((row) => row.length == QrCode.size), isTrue);
  });

  test('draws the three finder patterns', () {
    final matrix = QrCode.matrix('GL-ABCD-EFGH');

    for (final origin in [
      (0, 0),
      (QrCode.size - 7, 0),
      (0, QrCode.size - 7),
    ]) {
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 7; x++) {
          final distance = (x - 3).abs() > (y - 3).abs()
              ? (x - 3).abs()
              : (y - 3).abs();
          final expected = distance <= 1 || distance == 3;
          expect(
            matrix[origin.$2 + y][origin.$1 + x],
            expected,
            reason: 'finder module at ${origin.$1 + x}, ${origin.$2 + y}',
          );
        }
      }
    }
  });

  test('sets the required dark module', () {
    final matrix = QrCode.matrix('GL-ABCD-EFGH');

    expect(matrix[QrCode.size - 8][8], isTrue);
  });

  test('rejects payloads that do not fit version 1 byte mode', () {
    expect(() => QrCode.matrix(''), throwsArgumentError);
    expect(() => QrCode.matrix('123456789012345'), throwsArgumentError);
    expect(() => QrCode.matrix('café'), throwsArgumentError);
  });
}
