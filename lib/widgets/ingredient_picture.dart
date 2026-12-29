import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/ingredient_catalog.dart';
import '../models/models.dart';

/// Displays a simple, clean vector illustration identifying an ingredient.
/// Uses custom vector shapes so every ingredient has a recognizable picture
/// identically rendered across Android, iOS, and Web without external image fetches.
class IngredientPicture extends StatelessWidget {
  const IngredientPicture({
    super.key,
    required this.ingredientKey,
    this.size = 42,
    this.category,
  });

  final String ingredientKey;
  final double size;
  final IngredientCategory? category;

  @override
  Widget build(BuildContext context) {
    final resolvedCategory =
        category ?? IngredientCatalog.inferCategory(ingredientKey);
    final bgColor = _categoryBackground(resolvedCategory);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: bgColor.withValues(alpha: 0.7),
          width: 1,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 0.14),
        child: CustomPaint(
          painter: _IngredientVectorPainter(
            ingredientKey: ingredientKey,
            category: resolvedCategory,
          ),
        ),
      ),
    );
  }

  static Color _categoryBackground(IngredientCategory category) {
    return switch (category) {
      IngredientCategory.protein => const Color(0xFFFCEAE5),
      IngredientCategory.produce => const Color(0xFFE8F4EC),
      IngredientCategory.dairy => const Color(0xFFEAF2FA),
      IngredientCategory.grain => const Color(0xFFFBF1DF),
      IngredientCategory.pantry => const Color(0xFFF5ECE3),
      IngredientCategory.fat => const Color(0xFFFCF6DC),
      IngredientCategory.spice => const Color(0xFFF5EAEF),
      IngredientCategory.liquid => const Color(0xFFE7F3F6),
    };
  }
}

class _IngredientVectorPainter extends CustomPainter {
  _IngredientVectorPainter({
    required this.ingredientKey,
    required this.category,
  });

  final String ingredientKey;
  final IngredientCategory category;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    switch (ingredientKey) {
      case 'avocado':
        _drawAvocado(canvas, w, h, cx, cy);
      case 'tomato':
        _drawTomato(canvas, w, h, cx, cy);
      case 'apple':
        _drawApple(canvas, w, h, cx, cy);
      case 'banana':
        _drawBanana(canvas, w, h);
      case 'blueberries':
        _drawBlueberries(canvas, w, h);
      case 'strawberries':
        _drawStrawberry(canvas, w, h, cx);
      case 'lemon':
        _drawCitrus(canvas, w, h, cx, cy, const Color(0xFFF3C623));
      case 'lime':
        _drawCitrus(canvas, w, h, cx, cy, const Color(0xFF6BBF47));
      case 'carrot':
        _drawCarrot(canvas, w, h);
      case 'spinach':
      case 'kale':
        _drawLeafyGreen(canvas, w, h, ingredientKey == 'kale');
      case 'broccoli':
        _drawBroccoli(canvas, w, h, cx);
      case 'garlic':
        _drawGarlic(canvas, w, h, cx, cy);
      case 'onion':
        _drawOnion(canvas, w, h, cx, cy);
      case 'bell_pepper':
        _drawBellPepper(canvas, w, h, cx);
      case 'sweet_potato':
        _drawSweetPotato(canvas, w, h, cx, cy);
      case 'cucumber':
        _drawCucumber(canvas, w, h, cx, cy);
      case 'mushroom':
        _drawMushroom(canvas, w, h, cx);
      case 'eggs':
      case 'egg_whites':
        _drawEgg(canvas, w, h, cx, cy, ingredientKey == 'egg_whites');
      case 'salmon':
      case 'tuna':
        _drawFish(canvas, w, h, cx, cy, ingredientKey == 'salmon');
      case 'chicken_breast':
      case 'chicken_thigh':
      case 'ground_turkey':
      case 'ground_beef':
        _drawProteinCut(canvas, w, h, cx, cy, ingredientKey == 'ground_beef');
      case 'tofu':
        _drawTofu(canvas, w, h);
      case 'chickpeas':
      case 'black_beans':
      case 'lentils':
        _drawBeans(canvas, w, h, ingredientKey);
      case 'greek_yogurt':
      case 'sour_cream':
      case 'cottage_cheese':
        _drawBowlDairy(canvas, w, h, cx);
      case 'milk':
      case 'almond_milk':
        _drawCarton(canvas, w, h, ingredientKey == 'almond_milk');
      case 'cheddar':
      case 'feta':
      case 'parmesan':
        _drawCheese(canvas, w, h, ingredientKey == 'feta');
      case 'butter':
        _drawButter(canvas, w, h);
      case 'olive_oil':
      case 'avocado_oil':
        _drawOilBottle(canvas, w, h, cx);
      case 'oats':
      case 'rice':
      case 'quinoa':
      case 'pasta':
        _drawGrainBowl(canvas, w, h, cx, ingredientKey);
      case 'whole_wheat_bread':
      case 'tortilla':
        _drawBread(canvas, w, h, cx, ingredientKey == 'tortilla');
      case 'peanut_butter':
      case 'almond_butter':
      case 'honey':
      case 'maple_syrup':
        _drawJar(canvas, w, h, cx, ingredientKey);
      case 'chicken_broth':
      case 'vegetable_broth':
      case 'soy_sauce':
        _drawBrothPot(canvas, w, h, cx, ingredientKey);
      case 'chia_seeds':
      case 'almonds':
      case 'cumin':
      case 'cinnamon':
        _drawSpiceDots(canvas, w, h, ingredientKey);
      default:
        _drawCategoryFallback(canvas, w, h, cx, cy, category);
    }
  }

  void _drawAvocado(Canvas c, double w, double h, double cx, double cy) {
    final outer = Paint()..color = const Color(0xFF3E7B3F);
    final flesh = Paint()..color = const Color(0xFFC8E28A);
    final pit = Paint()..color = const Color(0xFF7B4B2A);
    c.drawOval(Rect.fromCenter(center: Offset(cx, cy + h * 0.04), width: w * 0.68, height: h * 0.84), outer);
    c.drawOval(Rect.fromCenter(center: Offset(cx, cy + h * 0.04), width: w * 0.54, height: h * 0.70), flesh);
    c.drawCircle(Offset(cx, cy + h * 0.14), w * 0.16, pit);
  }

  void _drawTomato(Canvas c, double w, double h, double cx, double cy) {
    final body = Paint()..color = const Color(0xFFD93B2B);
    final shine = Paint()..color = Colors.white.withValues(alpha: 0.35);
    final stem = Paint()
      ..color = const Color(0xFF3A7D3B)
      ..strokeWidth = w * 0.09
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    c.drawCircle(Offset(cx, cy + h * 0.06), w * 0.38, body);
    c.drawOval(Rect.fromCenter(center: Offset(cx - w * 0.12, cy - h * 0.04), width: w * 0.14, height: h * 0.22), shine);
    c.drawLine(Offset(cx, h * 0.14), Offset(cx, h * 0.28), stem);
    c.drawLine(Offset(cx - w * 0.16, h * 0.24), Offset(cx + w * 0.16, h * 0.24), stem);
  }

  void _drawApple(Canvas c, double w, double h, double cx, double cy) {
    final red = Paint()..color = const Color(0xFFCF3A32);
    final stem = Paint()
      ..color = const Color(0xFF6B4226)
      ..strokeWidth = w * 0.08
      ..strokeCap = StrokeCap.round;
    final leaf = Paint()..color = const Color(0xFF4C9A48);
    c.drawCircle(Offset(cx - w * 0.12, cy + h * 0.08), w * 0.28, red);
    c.drawCircle(Offset(cx + w * 0.12, cy + h * 0.08), w * 0.28, red);
    c.drawLine(Offset(cx, h * 0.26), Offset(cx + w * 0.04, h * 0.11), stem);
    c.drawOval(Rect.fromCenter(center: Offset(cx + w * 0.16, h * 0.19), width: w * 0.22, height: h * 0.11), leaf);
  }

  void _drawBanana(Canvas c, double w, double h) {
    final paint = Paint()
      ..color = const Color(0xFFF3CA3E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.22
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(w * 0.22, h * 0.72)
      ..quadraticBezierTo(w * 0.65, h * 0.76, w * 0.78, h * 0.22);
    c.drawPath(path, paint);
    final tip = Paint()..color = const Color(0xFF6D4C2F);
    c.drawCircle(Offset(w * 0.79, h * 0.19), w * 0.06, tip);
  }

  void _drawBlueberries(Canvas c, double w, double h) {
    final berry1 = Paint()..color = const Color(0xFF3E5296);
    final berry2 = Paint()..color = const Color(0xFF526BB8);
    final berry3 = Paint()..color = const Color(0xFF31417A);
    c.drawCircle(Offset(w * 0.34, h * 0.62), w * 0.22, berry1);
    c.drawCircle(Offset(w * 0.66, h * 0.62), w * 0.22, berry2);
    c.drawCircle(Offset(w * 0.50, h * 0.36), w * 0.22, berry3);
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.45);
    c.drawCircle(Offset(w * 0.44, h * 0.31), w * 0.05, dot);
  }

  void _drawStrawberry(Canvas c, double w, double h, double cx) {
    final path = Path()
      ..moveTo(cx, h * 0.88)
      ..quadraticBezierTo(w * 0.12, h * 0.55, w * 0.22, h * 0.32)
      ..quadraticBezierTo(cx, h * 0.22, w * 0.78, h * 0.32)
      ..quadraticBezierTo(w * 0.88, h * 0.55, cx, h * 0.88);
    c.drawPath(path, Paint()..color = const Color(0xFFD83748));
    final leaf = Paint()..color = const Color(0xFF47944A);
    c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.26), width: w * 0.42, height: h * 0.14), leaf);
    final seed = Paint()..color = const Color(0xFFFFE599);
    for (final pt in [Offset(0.4, 0.48), Offset(0.6, 0.48), Offset(0.5, 0.64)]) {
      c.drawCircle(Offset(w * pt.dx, h * pt.dy), w * 0.035, seed);
    }
  }

  void _drawCitrus(Canvas c, double w, double h, double cx, double cy, Color color) {
    final outer = Paint()..color = color;
    final inner = Paint()..color = Colors.white.withValues(alpha: 0.55);
    c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: w * 0.82, height: h * 0.64), outer);
    c.drawCircle(Offset(cx, cy), w * 0.20, inner);
    final spoke = Paint()
      ..color = color
      ..strokeWidth = w * 0.05;
    for (int i = 0; i < 4; i++) {
      final angle = i * math.pi / 4;
      c.drawLine(
        Offset(cx - math.cos(angle) * w * 0.18, cy - math.sin(angle) * w * 0.18),
        Offset(cx + math.cos(angle) * w * 0.18, cy + math.sin(angle) * w * 0.18),
        spoke,
      );
    }
  }

  void _drawCarrot(Canvas c, double w, double h) {
    final carrot = Path()
      ..moveTo(w * 0.22, h * 0.82)
      ..lineTo(w * 0.64, h * 0.28)
      ..lineTo(w * 0.78, h * 0.42)
      ..close();
    c.drawPath(carrot, Paint()..color = const Color(0xFFEB7D2A));
    final frond = Paint()
      ..color = const Color(0xFF3E8E41)
      ..strokeWidth = w * 0.08
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(w * 0.70, h * 0.34), Offset(w * 0.82, h * 0.16), frond);
    c.drawLine(Offset(w * 0.70, h * 0.34), Offset(w * 0.62, h * 0.14), frond);
  }

  void _drawLeafyGreen(Canvas c, double w, double h, bool dark) {
    final leafColor = dark ? const Color(0xFF285F3C) : const Color(0xFF459A55);
    final path = Path()
      ..moveTo(w * 0.24, h * 0.82)
      ..quadraticBezierTo(w * 0.18, h * 0.26, w * 0.76, h * 0.20)
      ..quadraticBezierTo(w * 0.82, h * 0.74, w * 0.24, h * 0.82);
    c.drawPath(path, Paint()..color = leafColor);
    final vein = Paint()
      ..color = const Color(0xFFA8E0AE)
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(w * 0.24, h * 0.82), Offset(w * 0.66, h * 0.32), vein);
  }

  void _drawBroccoli(Canvas c, double w, double h, double cx) {
    final stem = Paint()..color = const Color(0xFF7BB661);
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cx - w * 0.11, h * 0.50, w * 0.22, h * 0.34), Radius.circular(w * 0.07)),
      stem,
    );
    final crown = Paint()..color = const Color(0xFF337A42);
    c.drawCircle(Offset(cx - w * 0.18, h * 0.42), w * 0.18, crown);
    c.drawCircle(Offset(cx + w * 0.18, h * 0.42), w * 0.18, crown);
    c.drawCircle(Offset(cx, h * 0.30), w * 0.21, crown);
  }

  void _drawGarlic(Canvas c, double w, double h, double cx, double cy) {
    final bulb = Paint()..color = const Color(0xFFF3ECE2);
    final outline = Paint()
      ..color = const Color(0xFFBAAC9E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05;
    final path = Path()
      ..moveTo(cx, h * 0.14)
      ..quadraticBezierTo(w * 0.86, h * 0.44, w * 0.76, h * 0.76)
      ..quadraticBezierTo(cx, h * 0.90, w * 0.24, h * 0.76)
      ..quadraticBezierTo(w * 0.14, h * 0.44, cx, h * 0.14);
    c.drawPath(path, bulb);
    c.drawPath(path, outline);
    c.drawLine(Offset(cx, h * 0.24), Offset(cx, h * 0.80), outline);
  }

  void _drawOnion(Canvas c, double w, double h, double cx, double cy) {
    c.drawCircle(Offset(cx, cy + h * 0.08), w * 0.34, Paint()..color = const Color(0xFFD99A4E));
    c.drawCircle(
      Offset(cx, cy + h * 0.08),
      w * 0.22,
      Paint()
        ..color = const Color(0xFFF7E2C0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.06,
    );
    c.drawLine(
      Offset(cx, h * 0.24),
      Offset(cx, h * 0.10),
      Paint()
        ..color = const Color(0xFF6B8E4E)
        ..strokeWidth = w * 0.07
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawBellPepper(Canvas c, double w, double h, double cx) {
    final red = Paint()..color = const Color(0xFFE04C38);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.28, w * 0.26, h * 0.56), Radius.circular(w * 0.12)), red);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.54, h * 0.28, w * 0.26, h * 0.56), Radius.circular(w * 0.12)), red);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.35, h * 0.26, w * 0.30, h * 0.58), Radius.circular(w * 0.12)), Paint()..color = const Color(0xFFC93D2B));
    c.drawLine(
      Offset(cx, h * 0.26),
      Offset(cx + w * 0.05, h * 0.13),
      Paint()
        ..color = const Color(0xFF3E7D3B)
        ..strokeWidth = w * 0.08
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawSweetPotato(Canvas c, double w, double h, double cx, double cy) {
    c.save();
    c.translate(cx, cy);
    c.rotate(-0.45);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.84, height: h * 0.44), Paint()..color = const Color(0xFFCA6231));
    c.restore();
  }

  void _drawCucumber(Canvas c, double w, double h, double cx, double cy) {
    c.drawCircle(Offset(cx, cy), w * 0.36, Paint()..color = const Color(0xFF3E8447));
    c.drawCircle(Offset(cx, cy), w * 0.28, Paint()..color = const Color(0xFFD5F0C5));
    final seed = Paint()..color = const Color(0xFF7CB874);
    for (int i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      c.drawCircle(Offset(cx + math.cos(a) * w * 0.13, cy + math.sin(a) * w * 0.13), w * 0.035, seed);
    }
  }

  void _drawMushroom(Canvas c, double w, double h, double cx) {
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cx - w * 0.14, h * 0.48, w * 0.28, h * 0.34), Radius.circular(w * 0.08)),
      Paint()..color = const Color(0xFFE6DDD2),
    );
    final cap = Path()
      ..moveTo(w * 0.14, h * 0.52)
      ..quadraticBezierTo(cx, h * 0.08, w * 0.86, h * 0.52)
      ..close();
    c.drawPath(cap, Paint()..color = const Color(0xFF9C7B63));
  }

  void _drawEgg(Canvas c, double w, double h, double cx, double cy, bool whitesOnly) {
    final white = Paint()..color = Colors.white;
    final rim = Paint()
      ..color = const Color(0xFFD5CCC2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05;
    final rect = Rect.fromCenter(center: Offset(cx, cy), width: w * 0.64, height: h * 0.78);
    c.drawOval(rect, white);
    c.drawOval(rect, rim);
    if (!whitesOnly) {
      c.drawCircle(Offset(cx, cy + h * 0.06), w * 0.18, Paint()..color = const Color(0xFFF3A721));
    }
  }

  void _drawFish(Canvas c, double w, double h, double cx, double cy, bool salmon) {
    final fillet = Paint()..color = salmon ? const Color(0xFFEA7D5F) : const Color(0xFFD99594);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: w * 0.76, height: h * 0.48),
      Radius.circular(w * 0.18),
    );
    c.drawRRect(rect, fillet);
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round;
    for (final dx in [-0.18, 0.0, 0.18]) {
      c.drawLine(Offset(cx + w * dx - w * 0.05, cy - h * 0.16), Offset(cx + w * dx + w * 0.05, cy + h * 0.16), stripe);
    }
  }

  void _drawProteinCut(Canvas c, double w, double h, double cx, double cy, bool beef) {
    final color = beef ? const Color(0xFFB5453A) : const Color(0xFFE6A27C);
    final path = Path()
      ..moveTo(w * 0.22, h * 0.66)
      ..quadraticBezierTo(w * 0.14, h * 0.30, w * 0.50, h * 0.22)
      ..quadraticBezierTo(w * 0.86, h * 0.24, w * 0.80, h * 0.58)
      ..quadraticBezierTo(w * 0.62, h * 0.82, w * 0.22, h * 0.66);
    c.drawPath(path, Paint()..color = color);
    final mark = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(w * 0.38, h * 0.44), Offset(w * 0.56, h * 0.38), mark);
    c.drawLine(Offset(w * 0.42, h * 0.58), Offset(w * 0.62, h * 0.52), mark);
  }

  void _drawTofu(Canvas c, double w, double h) {
    final cube = Paint()..color = const Color(0xFFF7F2E7);
    final border = Paint()
      ..color = const Color(0xFFCBBFA8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05;
    final r1 = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.18, h * 0.36, w * 0.38, h * 0.38), Radius.circular(w * 0.06));
    final r2 = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.44, h * 0.24, w * 0.38, h * 0.38), Radius.circular(w * 0.06));
    c.drawRRect(r1, cube);
    c.drawRRect(r1, border);
    c.drawRRect(r2, cube);
    c.drawRRect(r2, border);
  }

  void _drawBeans(Canvas c, double w, double h, String key) {
    final color = switch (key) {
      'black_beans' => const Color(0xFF3A3639),
      'lentils' => const Color(0xFFD16638),
      _ => const Color(0xFFD8AE6E),
    };
    final paint = Paint()..color = color;
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.34, h * 0.42), width: w * 0.28, height: h * 0.24), paint);
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.66, h * 0.44), width: w * 0.28, height: h * 0.24), paint);
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.50, h * 0.68), width: w * 0.30, height: h * 0.24), paint);
  }

  void _drawBowlDairy(Canvas c, double w, double h, double cx) {
    final bowl = Path()
      ..moveTo(w * 0.16, h * 0.48)
      ..lineTo(w * 0.84, h * 0.48)
      ..quadraticBezierTo(w * 0.78, h * 0.84, cx, h * 0.84)
      ..quadraticBezierTo(w * 0.22, h * 0.84, w * 0.16, h * 0.48);
    c.drawPath(bowl, Paint()..color = const Color(0xFF4C7FA8));
    c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.44), width: w * 0.62, height: h * 0.24), Paint()..color = Colors.white);
  }

  void _drawCarton(Canvas c, double w, double h, bool plantBased) {
    final bodyColor = plantBased ? const Color(0xFFDEC39B) : const Color(0xFF5D9BD1);
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.26, h * 0.34, w * 0.48, h * 0.50), Radius.circular(w * 0.06)),
      Paint()..color = bodyColor,
    );
    final top = Path()
      ..moveTo(w * 0.26, h * 0.34)
      ..lineTo(w * 0.50, h * 0.16)
      ..lineTo(w * 0.74, h * 0.34)
      ..close();
    c.drawPath(top, Paint()..color = Colors.white);
    c.drawRect(Rect.fromLTWH(w * 0.34, h * 0.48, w * 0.32, h * 0.20), Paint()..color = Colors.white.withValues(alpha: 0.75));
  }

  void _drawCheese(Canvas c, double w, double h, bool feta) {
    final wedge = Path()
      ..moveTo(w * 0.16, h * 0.74)
      ..lineTo(w * 0.84, h * 0.74)
      ..lineTo(w * 0.74, h * 0.28)
      ..close();
    c.drawPath(wedge, Paint()..color = feta ? const Color(0xFFF4F1EA) : const Color(0xFFF0B429));
    final hole = Paint()..color = feta ? const Color(0xFFD3CEC4) : const Color(0xFFD38E16);
    c.drawCircle(Offset(w * 0.58, h * 0.58), w * 0.06, hole);
    c.drawCircle(Offset(w * 0.42, h * 0.64), w * 0.045, hole);
  }

  void _drawButter(Canvas c, double w, double h) {
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.16, h * 0.36, w * 0.68, h * 0.34), Radius.circular(w * 0.08)),
      Paint()..color = const Color(0xFFF6D55C),
    );
  }

  void _drawOilBottle(Canvas c, double w, double h, double cx) {
    c.drawRect(Rect.fromLTWH(cx - w * 0.08, h * 0.14, w * 0.16, h * 0.22), Paint()..color = const Color(0xFF7B9A3A));
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.26, h * 0.34, w * 0.48, h * 0.52), Radius.circular(w * 0.14)),
      Paint()..color = const Color(0xFFB5A92A),
    );
    c.drawCircle(Offset(cx, h * 0.60), w * 0.11, Paint()..color = const Color(0xFFE7DA64));
  }

  void _drawGrainBowl(Canvas c, double w, double h, double cx, String key) {
    final grainColor = switch (key) {
      'rice' => const Color(0xFFF8F6F0),
      'pasta' => const Color(0xFFE8B44C),
      _ => const Color(0xFFD8B787),
    };
    c.drawArc(Rect.fromLTWH(w * 0.18, h * 0.24, w * 0.64, h * 0.44), math.pi, math.pi, true, Paint()..color = grainColor);
    final bowl = Path()
      ..moveTo(w * 0.14, h * 0.48)
      ..lineTo(w * 0.86, h * 0.48)
      ..quadraticBezierTo(w * 0.78, h * 0.84, cx, h * 0.84)
      ..quadraticBezierTo(w * 0.22, h * 0.84, w * 0.14, h * 0.48);
    c.drawPath(bowl, Paint()..color = const Color(0xFFC85A32));
  }

  void _drawBread(Canvas c, double w, double h, double cx, bool tortilla) {
    if (tortilla) {
      c.drawCircle(Offset(cx, h * 0.50), w * 0.36, Paint()..color = const Color(0xFFE3C492));
      c.drawCircle(Offset(cx - w * 0.10, h * 0.44), w * 0.06, Paint()..color = const Color(0xFFB68A52));
      c.drawCircle(Offset(cx + w * 0.12, h * 0.58), w * 0.05, Paint()..color = const Color(0xFFB68A52));
      return;
    }
    final crust = Paint()..color = const Color(0xFFA76B38);
    final crumb = Paint()..color = const Color(0xFFEAD2AA);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.24, w * 0.60, h * 0.58), Radius.circular(w * 0.16)), crust);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.27, h * 0.31, w * 0.46, h * 0.44), Radius.circular(w * 0.10)), crumb);
  }

  void _drawJar(Canvas c, double w, double h, double cx, String key) {
    final fill = switch (key) {
      'honey' => const Color(0xFFE8A428),
      'maple_syrup' => const Color(0xFF9C4A1A),
      _ => const Color(0xFFB97D44),
    };
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.28, h * 0.16, w * 0.44, h * 0.12), Radius.circular(w * 0.04)), Paint()..color = const Color(0xFF5D655F));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.28, w * 0.56, h * 0.56), Radius.circular(w * 0.12)), Paint()..color = fill);
    c.drawRect(Rect.fromLTWH(w * 0.30, h * 0.46, w * 0.40, h * 0.20), Paint()..color = Colors.white.withValues(alpha: 0.78));
  }

  void _drawBrothPot(Canvas c, double w, double h, double cx, String key) {
    final liquid = key == 'soy_sauce'
        ? const Color(0xFF3E2922)
        : const Color(0xFFDFA33D);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.38, w * 0.60, h * 0.44), Radius.circular(w * 0.10)), Paint()..color = const Color(0xFF4F5D57));
    c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.38), width: w * 0.56, height: h * 0.14), Paint()..color = liquid);
  }

  void _drawSpiceDots(Canvas c, double w, double h, String key) {
    final color = key == 'chia_seeds'
        ? const Color(0xFF42474A)
        : const Color(0xFFA96434);
    final paint = Paint()..color = color;
    for (final pt in [
      Offset(0.32, 0.36),
      Offset(0.64, 0.34),
      Offset(0.48, 0.52),
      Offset(0.30, 0.66),
      Offset(0.66, 0.66),
    ]) {
      c.drawCircle(Offset(w * pt.dx, h * pt.dy), w * 0.10, paint);
    }
  }

  void _drawCategoryFallback(
    Canvas c,
    double w,
    double h,
    double cx,
    double cy,
    IngredientCategory cat,
  ) {
    switch (cat) {
      case IngredientCategory.protein:
        _drawProteinCut(c, w, h, cx, cy, false);
      case IngredientCategory.produce:
        _drawLeafyGreen(c, w, h, false);
      case IngredientCategory.dairy:
        _drawBowlDairy(c, w, h, cx);
      case IngredientCategory.grain:
        _drawGrainBowl(c, w, h, cx, 'oats');
      case IngredientCategory.fat:
        _drawOilBottle(c, w, h, cx);
      case IngredientCategory.liquid:
        _drawBrothPot(c, w, h, cx, 'chicken_broth');
      case IngredientCategory.spice:
        _drawSpiceDots(c, w, h, 'cumin');
      case IngredientCategory.pantry:
        _drawJar(c, w, h, cx, 'peanut_butter');
    }
  }

  @override
  bool shouldRepaint(covariant _IngredientVectorPainter oldDelegate) =>
      oldDelegate.ingredientKey != ingredientKey ||
      oldDelegate.category != category;
}
