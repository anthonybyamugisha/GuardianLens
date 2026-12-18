/// Parses a pairing code scanned from the parent app's QR code.
///
/// The parent app encodes a plain pairing code such as `GL-4829-ABCD`.
/// Scanned payloads are normalised to that display format, and any other
/// QR payload is rejected by returning null.
String? normalizeScannedPairingCode(String? raw) {
  if (raw == null) return null;

  final compact = raw.replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();
  if (!RegExp(r'^GL[A-Z0-9]{8}$').hasMatch(compact)) return null;

  return 'GL-${compact.substring(2, 6)}-${compact.substring(6)}';
}
