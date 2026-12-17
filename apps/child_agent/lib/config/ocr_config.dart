/// Central configuration for the on-device OCR + text-filter stage.
///
/// The OCR engine is Google ML Kit Text Recognition (pre-trained; no model is
/// trained by the project). The filter is a documented rule-based term list
/// loaded from [termAsset]; the list must come from a published, independent
/// source — the implementer must not author it.
class OcrConfig {
  const OcrConfig._();

  /// Master switch. When false, [OcrTextModerator] is never loaded and the
  /// pipeline behaves exactly as the visual-only baseline.
  static const bool enabled = true;

  /// Bundled term list (JSON). Replace the starter entries with the full,
  /// cited published list before the evaluation runs.
  static const String termAsset = 'assets/text/terms.json';

  /// ML Kit Latin script recogniser. English is the documented project scope.
  static const bool useLatinScript = true;

  /// Run OCR on every sampled frame (baseline) rather than only when the
  /// visual result is uncertain. The proposal allows a conditional strategy if
  /// baseline OCR is too slow; switch this to false to use that variant.
  static const bool runOnEveryFrame = true;

  /// When [runOnEveryFrame] is false, OCR runs only when the visual probability
  /// falls inside this band (uncertain region below the unsafe threshold).
  static const double conditionalLowerBound = 0.20;

  /// Upper bound used with [conditionalLowerBound]. Set by the caller to the
  /// active unsafe threshold; this is only the fallback default.
  static const double conditionalUpperBound = 0.60;

  /// Maximum OCR call time before the frame is reported as an OCR failure.
  static const Duration ocrTimeout = Duration(seconds: 3);
}
