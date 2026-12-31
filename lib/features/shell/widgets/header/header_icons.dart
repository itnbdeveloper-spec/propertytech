import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Exact 3-star sparkle SVG from `index.html` (`#aisG` gradient).
class AiSparkleIcon extends StatelessWidget {
  final double size;

  const AiSparkleIcon({super.key, this.size = 15});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AiSparklePainter()),
    );
  }
}

class _AiSparklePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24.0;
    final sy = size.height / 24.0;
    canvas.save();
    canvas.scale(sx, sy);

    final paint = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: AppShellTokens.aiSparkleColors,
        stops: const [0.0, 0.55, 1.0],
      ).createShader(const Rect.fromLTWH(0, 0, 24, 24));

    // Main 4-point star centered at (10, 10.9)
    final mainStar = Path()
      ..moveTo(10, 2.5)
      ..lineTo(11.6, 6.8)
      ..quadraticBezierTo(12.2, 8.6, 14.0, 9.2)
      ..lineTo(18.3, 11.0)
      ..lineTo(14.0, 12.6)
      ..quadraticBezierTo(12.2, 13.2, 11.6, 15.0)
      ..lineTo(10, 19.3)
      ..lineTo(8.4, 15.0)
      ..quadraticBezierTo(7.8, 13.2, 6.0, 12.6)
      ..lineTo(1.7, 11.0)
      ..lineTo(6.0, 9.2)
      ..quadraticBezierTo(7.8, 8.6, 8.4, 6.8)
      ..close();

    // Top-right mini sparkle
    final topMini = Path()
      ..moveTo(19, 1.0)
      ..lineTo(19.8, 3.1)
      ..lineTo(21.9, 3.9)
      ..lineTo(19.8, 4.7)
      ..lineTo(19, 6.8)
      ..lineTo(18.2, 4.7)
      ..lineTo(16.1, 3.9)
      ..lineTo(18.2, 3.1)
      ..close();

    // Bottom-right micro sparkle
    final bottomMini = Path()
      ..moveTo(19, 15.5)
      ..lineTo(19.6, 17.0)
      ..lineTo(21.1, 17.6)
      ..lineTo(19.6, 18.2)
      ..lineTo(19, 19.7)
      ..lineTo(18.4, 18.2)
      ..lineTo(16.9, 17.6)
      ..lineTo(18.4, 17.0)
      ..close();

    canvas.drawPath(mainStar, paint);
    canvas.drawPath(topMini, paint);
    canvas.drawPath(bottomMini, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Exact 3-line hamburger icon (`M4 6h16M4 12h16M4 18h16`) from `#sbToggle`.
class HeaderHamburgerIcon extends StatelessWidget {
  final Color color;
  final double size;

  const HeaderHamburgerIcon({
    super.key,
    required this.color,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _HamburgerPainter(color)),
    );
  }
}

class _HamburgerPainter extends CustomPainter {
  final Color color;
  _HamburgerPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawLine(const Offset(4, 6), const Offset(20, 6), paint);
    canvas.drawLine(const Offset(4, 12), const Offset(20, 12), paint);
    canvas.drawLine(const Offset(4, 18), const Offset(20, 18), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HamburgerPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Exact bell icon (`#ddNotif`) from `index.html`.
class HeaderBellIcon extends StatelessWidget {
  final Color color;
  final double size;

  const HeaderBellIcon({
    super.key,
    required this.color,
    this.size = 19,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BellPainter(color)),
    );
  }
}

class _BellPainter extends CustomPainter {
  final Color color;
  _BellPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final body = Path()
      ..moveTo(18, 8)
      ..arcToPoint(const Offset(6, 8), radius: const Radius.circular(6), clockwise: false)
      ..cubicTo(6, 12.5, 4.59, 13.96, 3.26, 15.33)
      ..arcToPoint(const Offset(4, 17), radius: const Radius.circular(1), clockwise: false)
      ..lineTo(20, 17)
      ..arcToPoint(const Offset(20.74, 15.33), radius: const Radius.circular(1), clockwise: false)
      ..cubicTo(19.41, 13.96, 18, 12.5, 18, 8);

    final clapper = Path()
      ..moveTo(10.27, 21)
      ..arcToPoint(
        const Offset(13.73, 21),
        radius: const Radius.circular(2),
        clockwise: false,
      );

    canvas.drawPath(body, paint);
    canvas.drawPath(clapper, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BellPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Exact speech bubble with 3 lines (`#ddMsg`) from `index.html`.
class HeaderMessagesIcon extends StatelessWidget {
  final Color color;
  final double size;

  const HeaderMessagesIcon({
    super.key,
    required this.color,
    this.size = 19,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MessagesPainter(color)),
    );
  }
}

class _MessagesPainter extends CustomPainter {
  final Color color;
  _MessagesPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bubble = Path()
      ..moveTo(4, 3)
      ..lineTo(20, 3)
      ..arcToPoint(const Offset(22, 5), radius: const Radius.circular(2))
      ..lineTo(22, 17)
      ..arcToPoint(const Offset(20, 19), radius: const Radius.circular(2))
      ..lineTo(6.83, 19)
      ..quadraticBezierTo(5.9, 19, 5.42, 19.59)
      ..lineTo(3.22, 21.79)
      ..arcToPoint(const Offset(2, 21.29), radius: const Radius.circular(0.71))
      ..lineTo(2, 5)
      ..arcToPoint(const Offset(4, 3), radius: const Radius.circular(2))
      ..close();

    canvas.drawPath(bubble, paint);
    canvas.drawLine(const Offset(7, 7), const Offset(15, 7), paint);
    canvas.drawLine(const Offset(7, 11), const Offset(17, 11), paint);
    canvas.drawLine(const Offset(7, 15), const Offset(13, 15), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MessagesPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Exact crisp submit arrow (`M5 12h14M13 6l6 6-6 6`, `stroke-width: 2.4`).
class HeaderArrowRightIcon extends StatelessWidget {
  final Color color;
  final double size;

  const HeaderArrowRightIcon({
    super.key,
    this.color = Colors.white,
    this.size = 15,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ArrowRightPainter(color)),
    );
  }
}

class _ArrowRightPainter extends CustomPainter {
  final Color color;
  _ArrowRightPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawLine(const Offset(5, 12), const Offset(19, 12), paint);
    final head = Path()
      ..moveTo(13, 6)
      ..lineTo(19, 12)
      ..lineTo(13, 18);
    canvas.drawPath(head, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ArrowRightPainter oldDelegate) =>
      oldDelegate.color != color;
}
