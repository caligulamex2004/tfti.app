import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Signature custom [OutlinedBorder] for **Royal**: tailored rounded corners
/// with a delicate gilded inner hairline and 4 miniature corner diamond pins.
class GildedCrestBorder extends OutlinedBorder {
  const GildedCrestBorder({
    super.side = BorderSide.none,
    this.radius = 12.0,
    required this.gildColor,
    this.showInnerFrame = true,
  });

  final double radius;
  final Color gildColor;
  final bool showInnerFrame;

  @override
  OutlinedBorder copyWith({
    BorderSide? side,
    double? radius,
    Color? gildColor,
    bool? showInnerFrame,
  }) {
    return GildedCrestBorder(
      side: side ?? this.side,
      radius: radius ?? this.radius,
      gildColor: gildColor ?? this.gildColor,
      showInnerFrame: showInnerFrame ?? this.showInnerFrame,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return GildedCrestBorder(
      side: side.scale(t),
      radius: radius * t,
      gildColor: gildColor,
      showInnerFrame: showInnerFrame,
    );
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final inset = side.strokeInset;
    final inner = inset > 0 ? rect.deflate(inset) : rect;
    return Path()
      ..addRRect(RRect.fromRectAndRadius(inner, Radius.circular(radius)));
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (rect.isEmpty) return;

    if (showInnerFrame && rect.width >= 64 && rect.height >= 40) {
      final innerRect = rect.deflate(4.0);
      final innerR = math.max(2.0, radius - 3.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(innerRect, Radius.circular(innerR)),
        Paint()
          ..color = gildColor.withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );

      final pinPaint = Paint()..color = gildColor.withValues(alpha: 0.78);
      const ds = 2.0;
      final pad = math.max(3.5, innerR * 0.45);
      final pins = <Offset>[
        Offset(innerRect.left + pad, innerRect.top + pad),
        Offset(innerRect.right - pad, innerRect.top + pad),
        Offset(innerRect.left + pad, innerRect.bottom - pad),
        Offset(innerRect.right - pad, innerRect.bottom - pad),
      ];
      for (final p in pins) {
        final diamond = Path()
          ..moveTo(p.dx, p.dy - ds)
          ..lineTo(p.dx + ds, p.dy)
          ..lineTo(p.dx, p.dy + ds)
          ..lineTo(p.dx - ds, p.dy)
          ..close();
        canvas.drawPath(diamond, pinPaint);
      }
    }

    if (side.style == BorderStyle.solid && side.width > 0) {
      final strokeRect = rect.deflate(side.strokeInset);
      canvas.drawRRect(
        RRect.fromRectAndRadius(strokeRect, Radius.circular(radius)),
        side.toPaint(),
      );
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GildedCrestBorder &&
        other.side == side &&
        other.radius == radius &&
        other.gildColor == gildColor &&
        other.showInnerFrame == showInnerFrame;
  }

  @override
  int get hashCode => Object.hash(side, radius, gildColor, showInnerFrame);
}

/// Signature custom [OutlinedBorder] for **CyberPunk** & **Knight Beyond**:
/// 45° chamfered HUD polygon with crisp illuminated corner bracket ticks.
class CyberHudBorder extends OutlinedBorder {
  const CyberHudBorder({
    super.side = BorderSide.none,
    this.chamfer = 12.0,
    required this.accentColor,
    this.secondaryAccentColor,
    this.showBrackets = true,
  });

  final double chamfer;
  final Color accentColor;
  final Color? secondaryAccentColor;
  final bool showBrackets;

  @override
  OutlinedBorder copyWith({
    BorderSide? side,
    double? chamfer,
    Color? accentColor,
    Color? secondaryAccentColor,
    bool? showBrackets,
  }) {
    return CyberHudBorder(
      side: side ?? this.side,
      chamfer: chamfer ?? this.chamfer,
      accentColor: accentColor ?? this.accentColor,
      secondaryAccentColor: secondaryAccentColor ?? this.secondaryAccentColor,
      showBrackets: showBrackets ?? this.showBrackets,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return CyberHudBorder(
      side: side.scale(t),
      chamfer: chamfer * t,
      accentColor: accentColor,
      secondaryAccentColor: secondaryAccentColor,
      showBrackets: showBrackets,
    );
  }

  Path _buildChamferPath(Rect rect) {
    if (rect.width <= 0 || rect.height <= 0) {
      return Path()..addRect(rect);
    }
    final c = math.min(
      chamfer,
      math.min(rect.width * 0.25, rect.height * 0.35),
    );
    return Path()
      ..moveTo(rect.left + c, rect.top)
      ..lineTo(rect.right - c, rect.top)
      ..lineTo(rect.right, rect.top + c)
      ..lineTo(rect.right, rect.bottom - c)
      ..lineTo(rect.right - c, rect.bottom)
      ..lineTo(rect.left + c, rect.bottom)
      ..lineTo(rect.left, rect.bottom - c)
      ..lineTo(rect.left, rect.top + c)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final inset = side.strokeInset;
    final inner = inset > 0 ? rect.deflate(inset) : rect;
    return _buildChamferPath(inner);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      _buildChamferPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (rect.isEmpty) return;

    if (side.style == BorderStyle.solid && side.width > 0) {
      final strokeRect = rect.deflate(side.strokeInset);
      canvas.drawPath(_buildChamferPath(strokeRect), side.toPaint());
    }

    if (showBrackets && rect.width >= 56 && rect.height >= 34) {
      final strokeRect = rect.deflate(math.max(0.8, side.strokeInset));
      final c = math.min(
        chamfer,
        math.min(strokeRect.width * 0.25, strokeRect.height * 0.35),
      );
      final leg = math.min(12.0, strokeRect.width * 0.14);

      final topLeftPaint = Paint()
        ..color = accentColor.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.square;

      final bottomRightPaint = Paint()
        ..color = (secondaryAccentColor ?? accentColor).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.square;

      final tl = Path()
        ..moveTo(strokeRect.left, strokeRect.top + c + leg * 0.5)
        ..lineTo(strokeRect.left, strokeRect.top + c)
        ..lineTo(strokeRect.left + c, strokeRect.top)
        ..lineTo(strokeRect.left + c + leg, strokeRect.top);
      canvas.drawPath(tl, topLeftPaint);

      final br = Path()
        ..moveTo(strokeRect.right, strokeRect.bottom - c - leg * 0.5)
        ..lineTo(strokeRect.right, strokeRect.bottom - c)
        ..lineTo(strokeRect.right - c, strokeRect.bottom)
        ..lineTo(strokeRect.right - c - leg, strokeRect.bottom);
      canvas.drawPath(br, bottomRightPaint);
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CyberHudBorder &&
        other.side == side &&
        other.chamfer == chamfer &&
        other.accentColor == accentColor &&
        other.secondaryAccentColor == secondaryAccentColor &&
        other.showBrackets == showBrackets;
  }

  @override
  int get hashCode =>
      Object.hash(side, chamfer, accentColor, secondaryAccentColor, showBrackets);
}

/// Signature custom [OutlinedBorder] for **El Grito**: handcrafted crisp tile
/// corners with a warm antique-gold inner frame and 4 tiny artisan corner dots.
class HeritageCraftBorder extends OutlinedBorder {
  const HeritageCraftBorder({
    super.side = BorderSide.none,
    this.radius = 6.0,
    required this.goldAccentColor,
    this.showInnerFrame = true,
  });

  final double radius;
  final Color goldAccentColor;
  final bool showInnerFrame;

  @override
  OutlinedBorder copyWith({
    BorderSide? side,
    double? radius,
    Color? goldAccentColor,
    bool? showInnerFrame,
  }) {
    return HeritageCraftBorder(
      side: side ?? this.side,
      radius: radius ?? this.radius,
      goldAccentColor: goldAccentColor ?? this.goldAccentColor,
      showInnerFrame: showInnerFrame ?? this.showInnerFrame,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return HeritageCraftBorder(
      side: side.scale(t),
      radius: radius * t,
      goldAccentColor: goldAccentColor,
      showInnerFrame: showInnerFrame,
    );
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final inset = side.strokeInset;
    final inner = inset > 0 ? rect.deflate(inset) : rect;
    return Path()
      ..addRRect(RRect.fromRectAndRadius(inner, Radius.circular(radius)));
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (rect.isEmpty) return;

    if (showInnerFrame && rect.width >= 60 && rect.height >= 36) {
      final innerRect = rect.deflate(3.5);
      final innerR = math.max(1.5, radius - 2.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(innerRect, Radius.circular(innerR)),
        Paint()
          ..color = goldAccentColor.withValues(alpha: 0.34)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.85,
      );

      final dotPaint = Paint()..color = goldAccentColor.withValues(alpha: 0.72);
      const r = 1.6;
      final corners = <Offset>[
        Offset(innerRect.left + 3.2, innerRect.top + 3.2),
        Offset(innerRect.right - 3.2, innerRect.top + 3.2),
        Offset(innerRect.left + 3.2, innerRect.bottom - 3.2),
        Offset(innerRect.right - 3.2, innerRect.bottom - 3.2),
      ];
      for (final c in corners) {
        canvas.drawCircle(c, r, dotPaint);
      }
    }

    if (side.style == BorderStyle.solid && side.width > 0) {
      final strokeRect = rect.deflate(side.strokeInset);
      canvas.drawRRect(
        RRect.fromRectAndRadius(strokeRect, Radius.circular(radius)),
        side.toPaint(),
      );
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HeritageCraftBorder &&
        other.side == side &&
        other.radius == radius &&
        other.goldAccentColor == goldAccentColor &&
        other.showInnerFrame == showInnerFrame;
  }

  @override
  int get hashCode =>
      Object.hash(side, radius, goldAccentColor, showInnerFrame);
}

/// Signature custom [OutlinedBorder] for **Lip Gloss**: plush rounded pill
/// shape with a subtle Y2K glossy top-edge specular sheen.
class GlossyPillBorder extends OutlinedBorder {
  const GlossyPillBorder({
    super.side = BorderSide.none,
    this.radius = 28.0,
    this.sheenColor = Colors.white,
    this.showSheen = true,
  });

  final double radius;
  final Color sheenColor;
  final bool showSheen;

  @override
  OutlinedBorder copyWith({
    BorderSide? side,
    double? radius,
    Color? sheenColor,
    bool? showSheen,
  }) {
    return GlossyPillBorder(
      side: side ?? this.side,
      radius: radius ?? this.radius,
      sheenColor: sheenColor ?? this.sheenColor,
      showSheen: showSheen ?? this.showSheen,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return GlossyPillBorder(
      side: side.scale(t),
      radius: radius * t,
      sheenColor: sheenColor,
      showSheen: showSheen,
    );
  }

  double _clampedRadius(Rect rect) =>
      math.min(radius, math.min(rect.width * 0.5, rect.height * 0.5));

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final inset = side.strokeInset;
    final inner = inset > 0 ? rect.deflate(inset) : rect;
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(inner, Radius.circular(_clampedRadius(inner))),
      );
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(_clampedRadius(rect))),
      );
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (rect.isEmpty) return;
    final r = _clampedRadius(rect);

    if (showSheen && rect.width >= 36 && rect.height >= 24) {
      final pad = math.max(r * 0.65, 10.0);
      if (rect.right - pad > rect.left + pad) {
        final topY = rect.top + math.max(1.5, side.width + 0.8);
        canvas.drawLine(
          Offset(rect.left + pad, topY),
          Offset(rect.right - pad, topY),
          Paint()
            ..color = sheenColor.withValues(alpha: 0.72)
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    if (side.style == BorderStyle.solid && side.width > 0) {
      final strokeRect = rect.deflate(side.strokeInset);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          strokeRect,
          Radius.circular(_clampedRadius(strokeRect)),
        ),
        side.toPaint(),
      );
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GlossyPillBorder &&
        other.side == side &&
        other.radius == radius &&
        other.sheenColor == sheenColor &&
        other.showSheen == showSheen;
  }

  @override
  int get hashCode => Object.hash(side, radius, sheenColor, showSheen);
}
