import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Duotone SVG identifiers matching `.nav .ni` in `index.html`.
enum SidebarIconKind {
  dashboard,
  properties,
  leads,
  campaignLeads,
  employees,
  reports,
  campaign,
  connections,
  sources,
  leadAllocation,
  library,
  settings,
  support,
  recycleBin,
}

/// Custom-painted duotone sidebar icon matching `.nav .ni` (`19x19` / `18x18`
/// with `0.12 -> 0.20 -> 0.28` `.fl` fill opacity and `1.06` hover scale).
class SidebarDuotoneIcon extends StatelessWidget {
  final SidebarIconKind kind;
  final Color color;
  final double size;
  final double fillOpacity;
  final bool hovered;

  const SidebarDuotoneIcon({
    super.key,
    required this.kind,
    required this.color,
    this.size = 19.0,
    this.fillOpacity = 0.12,
    this.hovered = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: hovered ? 1.06 : 1.0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _SidebarDuotonePainter(
            kind: kind,
            color: color,
            fillOpacity: fillOpacity,
          ),
        ),
      ),
    );
  }
}

class _SidebarDuotonePainter extends CustomPainter {
  final SidebarIconKind kind;
  final Color color;
  final double fillOpacity;

  const _SidebarDuotonePainter({
    required this.kind,
    required this.color,
    required this.fillOpacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24.0;
    final sy = size.height / 24.0;
    canvas.save();
    canvas.scale(sx, sy);

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: fillOpacity);

    final solidFillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = color;

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case SidebarIconKind.dashboard:
        final tl = RRect.fromRectAndRadius(
          const Rect.fromLTWH(3, 3, 8, 10),
          const Radius.circular(2),
        );
        canvas.drawRRect(tl, fillPaint);
        canvas.drawRRect(tl, strokePaint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13, 3, 8, 6),
            const Radius.circular(2),
          ),
          strokePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13, 11, 8, 10),
            const Radius.circular(2),
          ),
          strokePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3, 15, 8, 6),
            const Radius.circular(2),
          ),
          strokePaint,
        );
        break;

      case SidebarIconKind.properties:
        final bodyFill = Path()
          ..moveTo(5, 9.5)
          ..lineTo(12, 4)
          ..lineTo(19, 9.5)
          ..lineTo(19, 19)
          ..arcToPoint(
            const Offset(17, 21),
            radius: const Radius.circular(2),
          )
          ..lineTo(7, 21)
          ..arcToPoint(
            const Offset(5, 19),
            radius: const Radius.circular(2),
          )
          ..close();
        canvas.drawPath(bodyFill, fillPaint);

        final roof = Path()
          ..moveTo(3, 11)
          ..lineTo(12, 4)
          ..lineTo(21, 11);
        canvas.drawPath(roof, strokePaint);

        final walls = Path()
          ..moveTo(5, 9.5)
          ..lineTo(5, 19)
          ..arcToPoint(
            const Offset(7, 21),
            radius: const Radius.circular(2),
            clockwise: false,
          )
          ..lineTo(17, 21)
          ..arcToPoint(
            const Offset(19, 19),
            radius: const Radius.circular(2),
            clockwise: false,
          )
          ..lineTo(19, 9.5);
        canvas.drawPath(walls, strokePaint);

        final door = Path()
          ..moveTo(10, 21)
          ..lineTo(10, 16)
          ..arcToPoint(
            const Offset(14, 16),
            radius: const Radius.circular(2),
          )
          ..lineTo(14, 21);
        canvas.drawPath(door, strokePaint);
        break;

      case SidebarIconKind.leads:
        final card = RRect.fromRectAndRadius(
          const Rect.fromLTWH(3, 4, 18, 16),
          const Radius.circular(3),
        );
        canvas.drawRRect(card, fillPaint);
        canvas.drawRRect(card, strokePaint);
        canvas.drawCircle(const Offset(9, 10.5), 2.5, strokePaint);
        final shoulder = Path()
          ..moveTo(5.5, 17)
          ..arcToPoint(
            const Offset(12.5, 17),
            radius: const Radius.circular(3.5),
          );
        canvas.drawPath(shoulder, strokePaint);
        canvas.drawLine(const Offset(15, 9.5), const Offset(18, 9.5), strokePaint);
        canvas.drawLine(
          const Offset(15, 13.5),
          const Offset(18, 13.5),
          strokePaint,
        );
        break;

      case SidebarIconKind.campaignLeads:
        final horn = Path()
          ..moveTo(4, 10)
          ..lineTo(4, 14)
          ..arcToPoint(
            const Offset(5, 15),
            radius: const Radius.circular(1),
            clockwise: false,
          )
          ..lineTo(7, 15)
          ..lineTo(13, 19)
          ..lineTo(13, 5)
          ..lineTo(7, 9)
          ..lineTo(5, 9)
          ..arcToPoint(
            const Offset(4, 10),
            radius: const Radius.circular(1),
            clockwise: false,
          )
          ..close();
        canvas.drawPath(horn, fillPaint);
        canvas.drawPath(horn, strokePaint);
        final arc1 = Path()
          ..moveTo(16.5, 9)
          ..arcToPoint(
            const Offset(16.5, 15),
            radius: const Radius.circular(4),
          );
        final arc2 = Path()
          ..moveTo(19, 6.5)
          ..arcToPoint(
            const Offset(19, 17.5),
            radius: const Radius.circular(7.5),
          );
        canvas.drawPath(arc1, strokePaint);
        canvas.drawPath(arc2, strokePaint);
        break;

      case SidebarIconKind.employees:
        canvas.drawCircle(const Offset(9, 8), 3.5, fillPaint);
        canvas.drawCircle(const Offset(9, 8), 3.5, strokePaint);
        final frontBody = Path()
          ..moveTo(3, 20)
          ..arcToPoint(
            const Offset(15, 20),
            radius: const Radius.circular(6),
          );
        canvas.drawPath(frontBody, strokePaint);
        final rearHead = Path()
          ..moveTo(16, 4.6)
          ..arcToPoint(
            const Offset(16, 11.4),
            radius: const Radius.circular(3.5),
          );
        canvas.drawPath(rearHead, strokePaint);
        final rearBody = Path()
          ..moveTo(18, 14.6)
          ..arcToPoint(
            const Offset(21, 20),
            radius: const Radius.circular(6),
          );
        canvas.drawPath(rearBody, strokePaint);
        break;

      case SidebarIconKind.reports:
        final frame = RRect.fromRectAndRadius(
          const Rect.fromLTWH(3, 3, 18, 18),
          const Radius.circular(4),
        );
        canvas.drawRRect(frame, fillPaint);
        canvas.drawRRect(frame, strokePaint);
        canvas.drawLine(
          const Offset(8, 16.5),
          const Offset(8, 13.5),
          strokePaint,
        );
        canvas.drawLine(
          const Offset(12, 16.5),
          const Offset(12, 7.5),
          strokePaint,
        );
        canvas.drawLine(
          const Offset(16, 16.5),
          const Offset(16, 10.5),
          strokePaint,
        );
        break;

      case SidebarIconKind.campaign:
        canvas.drawCircle(const Offset(12, 12), 5, fillPaint);
        canvas.drawCircle(const Offset(12, 12), 9, strokePaint);
        canvas.drawCircle(const Offset(12, 12), 5, strokePaint);
        canvas.drawCircle(const Offset(12, 12), 1.3, solidFillPaint);
        break;

      case SidebarIconKind.connections:
        final link1 = Path()
          ..moveTo(10, 13)
          ..arcToPoint(
            const Offset(15.66, 13),
            radius: const Radius.circular(4),
            clockwise: false,
          )
          ..lineTo(18.66, 10)
          ..arcToPoint(
            const Offset(13, 4.34),
            radius: const Radius.circular(4),
            clockwise: false,
          )
          ..lineTo(11.8, 5.54);
        final link2 = Path()
          ..moveTo(14, 11)
          ..arcToPoint(
            const Offset(8.34, 11),
            radius: const Radius.circular(4),
            clockwise: false,
          )
          ..lineTo(5.34, 14)
          ..arcToPoint(
            const Offset(11, 19.66),
            radius: const Radius.circular(4),
            clockwise: false,
          )
          ..lineTo(12.2, 18.46);
        canvas.drawPath(link1, strokePaint);
        canvas.drawPath(link2, strokePaint);
        break;

      case SidebarIconKind.sources:
        const topOval = Rect.fromLTWH(4, 2.5, 16, 6);
        canvas.drawOval(topOval, fillPaint);
        canvas.drawOval(topOval, strokePaint);
        final mid = Path()
          ..moveTo(4, 5.5)
          ..lineTo(4, 11.5)
          ..arcToPoint(
            const Offset(20, 11.5),
            radius: const Radius.elliptical(8, 3),
            clockwise: false,
          )
          ..lineTo(20, 5.5);
        final bottom = Path()
          ..moveTo(4, 11.5)
          ..lineTo(4, 17.5)
          ..arcToPoint(
            const Offset(20, 17.5),
            radius: const Radius.elliptical(8, 3),
            clockwise: false,
          )
          ..lineTo(20, 11.5);
        canvas.drawPath(mid, strokePaint);
        canvas.drawPath(bottom, strokePaint);
        break;

      case SidebarIconKind.leadAllocation:
        canvas.drawCircle(const Offset(5.5, 12), 2.5, fillPaint);
        canvas.drawCircle(const Offset(5.5, 12), 2.5, strokePaint);
        final topBranch = Path()
          ..moveTo(8, 12)
          ..lineTo(10.5, 12)
          ..cubicTo(12.3, 12, 13.2, 11.1, 14.1, 9.4)
          ..lineTo(15, 8)
          ..lineTo(19, 8);
        final botBranch = Path()
          ..moveTo(10.5, 12)
          ..cubicTo(12.3, 12, 13.2, 12.9, 14.1, 14.6)
          ..lineTo(15, 16)
          ..lineTo(19, 16);
        final arrTop = Path()
          ..moveTo(17, 6)
          ..lineTo(19, 8)
          ..lineTo(17, 10);
        final arrBot = Path()
          ..moveTo(17, 14)
          ..lineTo(19, 16)
          ..lineTo(17, 18);
        canvas.drawPath(topBranch, strokePaint);
        canvas.drawPath(botBranch, strokePaint);
        canvas.drawPath(arrTop, strokePaint);
        canvas.drawPath(arrBot, strokePaint);
        break;

      case SidebarIconKind.library:
        final b1 = RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 3, 5, 18),
          const Radius.circular(1.5),
        );
        final b2 = RRect.fromRectAndRadius(
          const Rect.fromLTWH(10.5, 3, 5, 18),
          const Radius.circular(1.5),
        );
        final b3 = Path()
          ..moveTo(16.8, 4.4)
          ..lineTo(20.2, 3.5)
          ..lineTo(22.8, 19.3)
          ..lineTo(19.4, 20.2)
          ..close();
        canvas.drawRRect(b1, fillPaint);
        canvas.drawRRect(b1, strokePaint);
        canvas.drawRRect(b2, strokePaint);
        canvas.drawPath(b3, strokePaint);
        break;

      case SidebarIconKind.settings:
        canvas.drawCircle(const Offset(15, 6), 2.2, fillPaint);
        canvas.drawCircle(const Offset(9, 12), 2.2, fillPaint);
        canvas.drawCircle(const Offset(16, 18), 2.2, fillPaint);
        canvas.drawLine(const Offset(4, 6), const Offset(12.8, 6), strokePaint);
        canvas.drawLine(const Offset(17.2, 6), const Offset(20, 6), strokePaint);
        canvas.drawLine(const Offset(4, 12), const Offset(6.8, 12), strokePaint);
        canvas.drawLine(const Offset(11.2, 12), const Offset(20, 12), strokePaint);
        canvas.drawLine(const Offset(4, 18), const Offset(13.8, 18), strokePaint);
        canvas.drawLine(const Offset(18.2, 18), const Offset(20, 18), strokePaint);
        canvas.drawCircle(const Offset(15, 6), 2.2, strokePaint);
        canvas.drawCircle(const Offset(9, 12), 2.2, strokePaint);
        canvas.drawCircle(const Offset(16, 18), 2.2, strokePaint);
        break;

      case SidebarIconKind.support:
        canvas.drawCircle(const Offset(12, 12), 4, fillPaint);
        canvas.drawCircle(const Offset(12, 12), 9, strokePaint);
        canvas.drawCircle(const Offset(12, 12), 4, strokePaint);
        final s = 9 * math.cos(math.pi / 4);
        final r = 4 * math.cos(math.pi / 4);
        canvas.drawLine(Offset(12 - s, 12 - s), Offset(12 - r, 12 - r), strokePaint);
        canvas.drawLine(Offset(12 + r, 12 + r), Offset(12 + s, 12 + s), strokePaint);
        canvas.drawLine(Offset(12 + s, 12 - s), Offset(12 + r, 12 - r), strokePaint);
        canvas.drawLine(Offset(12 - r, 12 + r), Offset(12 - s, 12 + s), strokePaint);
        break;

      case SidebarIconKind.recycleBin:
        final binFill = Path()
          ..moveTo(6, 7)
          ..lineTo(18, 7)
          ..lineTo(17, 19.5)
          ..arcToPoint(
            const Offset(15, 21),
            radius: const Radius.circular(2),
          )
          ..lineTo(9, 21)
          ..arcToPoint(
            const Offset(7, 19.5),
            radius: const Radius.circular(2),
          )
          ..close();
        canvas.drawPath(binFill, fillPaint);
        canvas.drawLine(const Offset(4, 7), const Offset(20, 7), strokePaint);
        final handle = Path()
          ..moveTo(9, 7)
          ..lineTo(9, 4.5)
          ..arcToPoint(
            const Offset(10.5, 3),
            radius: const Radius.circular(1.5),
          )
          ..lineTo(13.5, 3)
          ..arcToPoint(
            const Offset(15, 4.5),
            radius: const Radius.circular(1.5),
          )
          ..lineTo(15, 7);
        canvas.drawPath(handle, strokePaint);
        final binStroke = Path()
          ..moveTo(6, 7)
          ..lineTo(7, 19.5)
          ..arcToPoint(
            const Offset(9, 21),
            radius: const Radius.circular(2),
            clockwise: false,
          )
          ..lineTo(15, 21)
          ..arcToPoint(
            const Offset(17, 19.5),
            radius: const Radius.circular(2),
            clockwise: false,
          )
          ..lineTo(18, 7);
        canvas.drawPath(binStroke, strokePaint);
        canvas.drawLine(const Offset(10, 11), const Offset(10, 17), strokePaint);
        canvas.drawLine(const Offset(14, 11), const Offset(14, 17), strokePaint);
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SidebarDuotonePainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.color != color ||
      oldDelegate.fillOpacity != fillOpacity;
}
