/// Visual styling configuration and presets for [HtmlConverter] output.
class HtmlReceiptStyle {
  const HtmlReceiptStyle({
    this.fontFamily = 'Helvetica, Arial, sans-serif',
    this.fontSize = '1.8em',
    this.fullBleed = true,
    this.backgroundColor = '#ffffff',
    this.showCardShadow = false,
    this.borderRadiusPx = 0,
    this.receiptWidthPx = 576,
  });

  static const HtmlReceiptStyle classic = HtmlReceiptStyle();

  /// Monospace thermal-paper card preview — ideal for in-app WebView previews.
  static const HtmlReceiptStyle thermalCard = HtmlReceiptStyle(
    fontFamily: "'Courier New', Courier, monospace",
    fontSize: '14px',
    fullBleed: false,
    backgroundColor: '#eeeeee',
    showCardShadow: true,
    borderRadiusPx: 8,
    receiptWidthPx: 384,
  );

  /// CSS `font-family` stack applied to the receipt document.
  final String fontFamily;

  /// Base CSS `font-size` applied to `body` (all `.size-*` tiers scale in `em`
  /// relative to this value).
  final String fontSize;

  /// When `true`, removes outer margins/padding and pins `html`, `body`, and
  /// `.receipt` to [receiptWidthPx] at `(0, 0)` for pixel-exact capture.
  final bool fullBleed;

  /// Outer `html`/`body` background CSS color.
  final String backgroundColor;

  /// Whether `.receipt` renders an elevated drop shadow.
  final bool showCardShadow;

  /// Corner radius of `.receipt` in pixels.
  final int borderRadiusPx;

  /// Target width of the receipt container in CSS pixels.
  final int receiptWidthPx;

  /// Returns a copy of this style with the specified fields replaced.
  HtmlReceiptStyle copyWith({
    String? fontFamily,
    String? fontSize,
    bool? fullBleed,
    String? backgroundColor,
    bool? showCardShadow,
    int? borderRadiusPx,
    int? receiptWidthPx,
  }) {
    return HtmlReceiptStyle(
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
      fullBleed: fullBleed ?? this.fullBleed,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      showCardShadow: showCardShadow ?? this.showCardShadow,
      borderRadiusPx: borderRadiusPx ?? this.borderRadiusPx,
      receiptWidthPx: receiptWidthPx ?? this.receiptWidthPx,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HtmlReceiptStyle &&
        other.fontFamily == fontFamily &&
        other.fontSize == fontSize &&
        other.fullBleed == fullBleed &&
        other.backgroundColor == backgroundColor &&
        other.showCardShadow == showCardShadow &&
        other.borderRadiusPx == borderRadiusPx &&
        other.receiptWidthPx == receiptWidthPx;
  }

  @override
  int get hashCode => Object.hash(
        fontFamily,
        fontSize,
        fullBleed,
        backgroundColor,
        showCardShadow,
        borderRadiusPx,
        receiptWidthPx,
      );
}
