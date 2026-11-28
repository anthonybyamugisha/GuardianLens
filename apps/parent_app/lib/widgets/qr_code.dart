import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A small, dependency-free QR encoder for short ASCII payloads.
///
/// GuardianLens only needs to encode an 11-character pairing code, so this
/// supports byte mode, version 1 (21x21) and error-correction level M. Keeping
/// it in-tree avoids adding a QR package to the parent app's lockfile.
class QrCode {
  QrCode._();

  static const int size = 21;
  static const int dataCodewords = 16;
  static const int eccCodewords = 10;

  /// Returns a square boolean matrix where `true` means a dark module.
  static List<List<bool>> matrix(String text) {
    final bytes = text.codeUnits;
    if (bytes.isEmpty || bytes.length > 14) {
      throw ArgumentError.value(
        text,
        'text',
        'Version 1 byte-mode QR codes hold 1 to 14 ASCII characters.',
      );
    }
    for (final byte in bytes) {
      if (byte > 0x7F) {
        throw ArgumentError.value(text, 'text', 'Only ASCII payloads are supported.');
      }
    }

    final data = _dataCodewords(bytes);
    final codewords = <int>[...data, ..._ecc(data)];
    final bits = <bool>[];
    for (final byte in codewords) {
      for (var bit = 7; bit >= 0; bit--) {
        bits.add((byte >> bit & 1) == 1);
      }
    }

    final reserved = List.generate(
      size,
      (_) => List<bool>.filled(size, false, growable: false),
      growable: false,
    );
    final modules = List.generate(
      size,
      (_) => List<bool>.filled(size, false, growable: false),
      growable: false,
    );

    _drawFinders(modules);
    _drawTiming(modules);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        reserved[y][x] = _isFunctionModule(x, y);
      }
    }
    _drawData(modules, reserved, bits);

    var bestMask = 0;
    var bestPenalty = 1 << 30;
    for (var mask = 0; mask < 8; mask++) {
      final candidate = _applyMask(modules, reserved, mask);
      _drawFormatInfo(candidate, mask);
      final penalty = _penalty(candidate);
      if (penalty < bestPenalty) {
        bestPenalty = penalty;
        bestMask = mask;
      }
    }

    final result = _applyMask(modules, reserved, bestMask);
    _drawFormatInfo(result, bestMask);
    return result;
  }

  static List<int> _dataCodewords(List<int> bytes) {
    final bits = <bool>[];
    void append(int value, int length) {
      for (var i = length - 1; i >= 0; i--) {
        bits.add((value >> i & 1) == 1);
      }
    }

    append(4, 4); // Byte mode (0b0100).
    append(bytes.length, 8); // Version 1 character count.
    for (final byte in bytes) {
      append(byte, 8);
    }

    const capacity = dataCodewords * 8;
    append(0, math.min(4, capacity - bits.length));
    while (bits.length % 8 != 0) {
      bits.add(false);
    }
    var pad = 0xEC;
    while (bits.length < capacity) {
      append(pad, 8);
      pad = pad == 0xEC ? 0x11 : 0xEC;
    }

    final result = <int>[];
    for (var i = 0; i < bits.length; i += 8) {
      var byte = 0;
      for (var j = 0; j < 8; j++) {
        byte = (byte << 1) | (bits[i + j] ? 1 : 0);
      }
      result.add(byte);
    }
    return result;
  }

  static final List<int> _exp = _buildExp();

  static List<int> _buildExp() {
    final result = <int>[1];
    for (var i = 1; i < 256; i++) {
      result.add(_multiply(result[i - 1], 2));
    }
    return result;
  }

  static int _multiply(int x, int y) {
    var z = 0;
    for (var i = 7; i >= 0; i--) {
      z = (z << 1) ^ ((z >> 7) * 0x11D);
      z ^= ((y >> i) & 1) * x;
      z &= 0xFF;
    }
    return z;
  }

  static final List<int> _generator = _buildGenerator(eccCodewords);

  static List<int> _buildGenerator(int degree) {
    var result = <int>[1];
    for (var i = 0; i < degree; i++) {
      final next = List<int>.filled(result.length + 1, 0);
      for (var j = 0; j < result.length; j++) {
        next[j] ^= result[j];
        next[j + 1] ^= _multiply(result[j], _exp[i]);
      }
      result = next;
    }
    return result;
  }

  static List<int> _ecc(List<int> data) {
    final remainder = List<int>.filled(eccCodewords, 0, growable: true);
    for (final byte in data) {
      final factor = byte ^ remainder[0];
      remainder
        ..removeAt(0)
        ..add(0);
      for (var i = 0; i < eccCodewords; i++) {
        remainder[i] ^= _multiply(_generator[i + 1], factor);
      }
    }
    return remainder;
  }

  static void _drawFinders(List<List<bool>> modules) {
    for (final center in [
      const [3, 3],
      const [size - 4, 3],
      const [3, size - 4],
    ]) {
      for (var dy = -4; dy <= 4; dy++) {
        for (var dx = -4; dx <= 4; dx++) {
          final x = center[0] + dx;
          final y = center[1] + dy;
          if (x < 0 || x >= size || y < 0 || y >= size) continue;
          final distance = math.max(dx.abs(), dy.abs());
          modules[y][x] = distance <= 1 || distance == 3;
        }
      }
    }
  }

  static void _drawTiming(List<List<bool>> modules) {
    for (var i = 8; i < size - 8; i++) {
      modules[6][i] = i.isEven;
      modules[i][6] = i.isEven;
    }
  }

  static bool _isFunctionModule(int x, int y) {
    if (x <= 8 && y <= 8) return true;
    if (x >= size - 8 && y <= 8) return true;
    if (x <= 8 && y >= size - 8) return true;
    if (x == 6 || y == 6) return true;
    return false;
  }

  static void _drawData(
    List<List<bool>> modules,
    List<List<bool>> reserved,
    List<bool> bits,
  ) {
    var index = 0;
    for (var right = size - 1; right >= 1; right -= 2) {
      final column = right <= 6 ? right - 1 : right;
      for (var vertical = 0; vertical < size; vertical++) {
        final upward = ((column + 1) & 2) == 0;
        final y = upward ? size - 1 - vertical : vertical;
        for (var j = 0; j < 2; j++) {
          final x = column - j;
          if (!reserved[y][x] && index < bits.length) {
            modules[y][x] = bits[index++];
          }
        }
      }
    }
  }

  static List<List<bool>> _applyMask(
    List<List<bool>> source,
    List<List<bool>> reserved,
    int mask,
  ) {
    final result = List.generate(
      size,
      (y) => List<bool>.from(source[y], growable: false),
      growable: false,
    );
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (reserved[y][x]) continue;
        final invert = switch (mask) {
          0 => (x + y) % 2 == 0,
          1 => y % 2 == 0,
          2 => x % 3 == 0,
          3 => (x + y) % 3 == 0,
          4 => (x ~/ 3 + y ~/ 2) % 2 == 0,
          5 => (x * y) % 2 + (x * y) % 3 == 0,
          6 => ((x * y) % 2 + (x * y) % 3) % 2 == 0,
          _ => ((x + y) % 2 + (x * y) % 3) % 2 == 0,
        };
        if (invert) result[y][x] = !result[y][x];
      }
    }
    return result;
  }

  static void _drawFormatInfo(List<List<bool>> modules, int mask) {
    // Error-correction level M has format bits 00.
    final data = mask; // (0 << 3) | mask
    var remainder = data;
    for (var i = 0; i < 10; i++) {
      remainder = (remainder << 1) ^ ((remainder >> 9) * 0x537);
    }
    final bits = ((data << 10) | remainder) ^ 0x5412;

    bool bit(int index) => (bits >> index & 1) == 1;
    void set(int x, int y, bool dark) => modules[y][x] = dark;

    for (var i = 0; i <= 5; i++) {
      set(8, i, bit(i));
    }
    set(8, 7, bit(6));
    set(8, 8, bit(7));
    set(7, 8, bit(8));
    for (var i = 9; i < 15; i++) {
      set(14 - i, 8, bit(i));
    }

    for (var i = 0; i < 8; i++) {
      set(size - 1 - i, 8, bit(i));
    }
    for (var i = 8; i < 15; i++) {
      set(8, size - 15 + i, bit(i));
    }
    set(8, size - 8, true);
  }

  static int _penalty(List<List<bool>> modules) {
    var penalty = 0;

    for (var y = 0; y < size; y++) {
      penalty += _linePenalty([for (var x = 0; x < size; x++) modules[y][x]]);
    }
    for (var x = 0; x < size; x++) {
      penalty += _linePenalty([for (var y = 0; y < size; y++) modules[y][x]]);
    }

    for (var y = 0; y < size - 1; y++) {
      for (var x = 0; x < size - 1; x++) {
        final value = modules[y][x];
        if (modules[y][x + 1] == value &&
            modules[y + 1][x] == value &&
            modules[y + 1][x + 1] == value) {
          penalty += 3;
        }
      }
    }

    const pattern = [true, false, true, true, true, false, true];
    for (var y = 0; y < size; y++) {
      for (var x = 0; x + 11 <= size; x++) {
        if (_matches(modules[y], x, pattern, false) ||
            _matches(modules[y], x, pattern, true)) {
          penalty += 40;
        }
      }
    }
    for (var x = 0; x < size; x++) {
      final column = [for (var y = 0; y < size; y++) modules[y][x]];
      for (var y = 0; y + 11 <= size; y++) {
        if (_matches(column, y, pattern, false) ||
            _matches(column, y, pattern, true)) {
          penalty += 40;
        }
      }
    }

    final dark = modules.expand((row) => row).where((value) => value).length;
    final deviation = (dark * 100 ~/ (size * size) - 50).abs();
    penalty += (deviation ~/ 5) * 10;
    return penalty;
  }

  static bool _matches(
    List<bool> line,
    int start,
    List<bool> pattern,
    bool inverse,
  ) {
    for (var i = 0; i < 4; i++) {
      final index = start + i;
      if (index < 0 || index >= line.length || line[index]) return false;
    }
    for (var i = 0; i < pattern.length; i++) {
      final value = pattern[i] != inverse;
      if (line[start + 4 + i] != value) return false;
    }
    for (var i = 0; i < 4; i++) {
      final index = start + 11 + i;
      if (index >= line.length || line[index]) return false;
    }
    return true;
  }

  static int _linePenalty(List<bool> line) {
    var penalty = 0;
    var run = 1;
    for (var i = 1; i < line.length; i++) {
      if (line[i] == line[i - 1]) {
        run++;
      } else {
        if (run >= 5) penalty += 3 + run - 5;
        run = 1;
      }
    }
    if (run >= 5) penalty += 3 + run - 5;
    return penalty;
  }
}

/// Paints the QR matrix with the four-module quiet zone scanners require.
class QrCodeView extends StatelessWidget {
  const QrCodeView({
    super.key,
    required this.value,
    this.size = 168,
    this.backgroundColor = Colors.white,
    this.foregroundColor = Colors.black,
  });

  final String value;
  final double size;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final matrix = QrCode.matrix(value);
    return CustomPaint(
      size: Size.square(size),
      painter: _QrPainter(
        matrix: matrix,
        background: backgroundColor,
        foreground: foregroundColor,
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  const _QrPainter({
    required this.matrix,
    required this.background,
    required this.foreground,
  });

  final List<List<bool>> matrix;
  final Color background;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    final count = matrix.length;
    final cell = size.width / (count + 8); // Four modules of quiet zone each side.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = background,
    );
    final paint = Paint()..color = foreground;
    for (var y = 0; y < count; y++) {
      for (var x = 0; x < count; x++) {
        if (!matrix[y][x]) continue;
        canvas.drawRect(
          Rect.fromLTWH((x + 4) * cell, (y + 4) * cell, cell + 0.5, cell + 0.5),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.matrix != matrix ||
      oldDelegate.background != background ||
      oldDelegate.foreground != foreground;
}
