import 'package:flutter/material.dart';

/// Vector-sharp Neo-Brutalist logo mark for Brutal Wallz.
///
/// Renders a thick-bordered cream card with a hard black offset shadow,
/// top-right accent blocks, and a geometric "BW" monogram.
/// [shadowProgress] (0.0 to 1.0) animates the hard drop shadow sliding out
/// from behind the card.
class BrutalLogoMark extends StatelessWidget {
  const BrutalLogoMark({
    super.key,
    this.size = 120,
    this.shadowProgress = 1.0,
    this.showBackground = false,
    this.backgroundColor = const Color(0xFFFDE047),
  });

  /// Square dimension of the logo mark in logical pixels.
  final double size;

  /// Normalized progress (0.0 to 1.0) controlling the hard drop shadow offset.
  final double shadowProgress;

  /// Whether to paint a solid square background behind the mark.
  final bool showBackground;

  /// Background color used when [showBackground] is true.
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: BrutalLogoPainter(
          shadowProgress: shadowProgress,
          showBackground: showBackground,
          backgroundColor: backgroundColor,
        ),
      ),
    );
  }
}

/// CustomPainter that draws the Brutal Wallz geometric emblem.
///
/// Shared between the live Flutter [SplashPage] and the asset icon generator
/// so the app drawer icon, native splash, and animated splash match pixel-for-pixel.
class BrutalLogoPainter extends CustomPainter {
  BrutalLogoPainter({
    this.shadowProgress = 1.0,
    this.showBackground = false,
    this.backgroundColor = const Color(0xFFFDE047),
    this.cardInsetRatio = 0.08,
  });

  final double shadowProgress;
  final bool showBackground;
  final Color backgroundColor;

  /// Controls padding around the card (0.08 for UI mark, ~0.22 for adaptive safe zone).
  final double cardInsetRatio;

  static const Color _cream = Color(0xFFF4F0E6);
  static const Color _ink = Color(0xFF000000);
  static const Color _pink = Color(0xFFF9A8D4);
  static const Color _blue = Color(0xFF93C5FD);
  static const Color _yellow = Color(0xFFFDE047);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;

    if (showBackground) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = backgroundColor,
      );
    }

    final inset = s * cardInsetRatio;
    final maxShadow = s * 0.065;
    final shadowOffset = maxShadow * shadowProgress.clamp(0.0, 1.0);

    // Center the card+shadow composition within the available bounds.
    final cardSize = s - inset * 2 - maxShadow;
    final cardLeft = inset;
    final cardTop = inset;
    final cardRect = Rect.fromLTWH(cardLeft, cardTop, cardSize, cardSize);

    final inkPaint = Paint()..color = _ink;

    // 1. Hard offset drop shadow
    if (shadowOffset > 0.2) {
      canvas.drawRect(
        cardRect.shift(Offset(shadowOffset, shadowOffset)),
        inkPaint,
      );
    }

    // 2. Main cream card body
    canvas.drawRect(cardRect, Paint()..color = _cream);

    // 3. Top-right neo-brutalist color accent strip (pink + blue + yellow)
    final strokeW = (cardSize * 0.068).clamp(2.0, 64.0);
    final innerLeft = cardRect.left + strokeW;
    final innerTop = cardRect.top + strokeW;
    final innerSize = cardSize - strokeW * 2;

    final stripH = innerSize * 0.19;
    final blockW = innerSize / 3;
    canvas.drawRect(
      Rect.fromLTWH(innerLeft, innerTop, blockW, stripH),
      Paint()..color = _yellow,
    );
    canvas.drawRect(
      Rect.fromLTWH(innerLeft + blockW, innerTop, blockW, stripH),
      Paint()..color = _pink,
    );
    canvas.drawRect(
      Rect.fromLTWH(innerLeft + blockW * 2, innerTop, blockW, stripH),
      Paint()..color = _blue,
    );

    // Divider line under the accent strip
    final dividerY = innerTop + stripH;
    canvas.drawRect(
      Rect.fromLTWH(innerLeft, dividerY, innerSize, strokeW * 0.72),
      inkPaint,
    );

    // 4. Bold geometric "BW" monogram in the lower chamber
    final monoTop = dividerY + strokeW * 0.72 + innerSize * 0.11;
    final monoBottom = innerTop + innerSize - innerSize * 0.11;
    final monoH = monoBottom - monoTop;
    final monoLeft = innerLeft + innerSize * 0.10;
    final monoRight = innerLeft + innerSize - innerSize * 0.10;
    final monoW = monoRight - monoLeft;

    final glyphStroke = (innerSize * 0.105).clamp(2.0, 80.0);
    final gap = monoW * 0.09;
    final bWidth = (monoW - gap) * 0.44;
    final wWidth = (monoW - gap) * 0.56;

    _drawGeometricB(
      canvas,
      Rect.fromLTWH(monoLeft, monoTop, bWidth, monoH),
      glyphStroke,
      inkPaint,
    );

    _drawGeometricW(
      canvas,
      Rect.fromLTWH(monoLeft + bWidth + gap, monoTop, wWidth, monoH),
      glyphStroke,
      inkPaint,
    );

    // 5. Thick outer ink border drawn last for razor-sharp edges
    final borderPaint = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeJoin = StrokeJoin.miter;
    canvas.drawRect(
      cardRect.deflate(strokeW / 2),
      borderPaint,
    );
  }

  void _drawGeometricB(
    Canvas canvas,
    Rect bounds,
    double stroke,
    Paint paint,
  ) {
    final l = bounds.left;
    final t = bounds.top;
    final w = bounds.width;
    final h = bounds.height;
    final midY = t + h * 0.5;
    final upperR = l + w * 0.88;
    final lowerR = l + w;

    // Left vertical stem
    canvas.drawRect(Rect.fromLTWH(l, t, stroke, h), paint);
    // Top bar
    canvas.drawRect(Rect.fromLTWH(l, t, upperR - l, stroke), paint);
    // Middle bar
    canvas.drawRect(
      Rect.fromLTWH(l, midY - stroke / 2, lowerR - l, stroke),
      paint,
    );
    // Bottom bar
    canvas.drawRect(Rect.fromLTWH(l, t + h - stroke, lowerR - l, stroke), paint);
    // Upper right stem
    canvas.drawRect(
      Rect.fromLTWH(upperR - stroke, t, stroke, midY - t),
      paint,
    );
    // Lower right stem
    canvas.drawRect(
      Rect.fromLTWH(lowerR - stroke, midY, stroke, t + h - midY),
      paint,
    );
  }

  void _drawGeometricW(
    Canvas canvas,
    Rect bounds,
    double stroke,
    Paint paint,
  ) {
    final l = bounds.left;
    final t = bounds.top;
    final w = bounds.width;
    final h = bounds.height;

    final path = Path()
      ..moveTo(l + stroke * 0.45, t + stroke * 0.1)
      ..lineTo(l + w * 0.24, t + h - stroke * 0.45)
      ..lineTo(l + w * 0.50, t + h * 0.34)
      ..lineTo(l + w * 0.76, t + h - stroke * 0.45)
      ..lineTo(l + w - stroke * 0.45, t + stroke * 0.1);

    final strokePaint = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant BrutalLogoPainter oldDelegate) {
    return oldDelegate.shadowProgress != shadowProgress ||
        oldDelegate.showBackground != showBackground ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.cardInsetRatio != cardInsetRatio;
  }
}
