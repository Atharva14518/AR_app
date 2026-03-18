// lib/ar/widgets/ar_compass_indicator.dart
// Compass indicator widget for AR view

import 'package:flutter/material.dart';
import 'dart:math' as math;

class ARCompassIndicator extends StatelessWidget {
  final double heading;

  const ARCompassIndicator({super.key, required this.heading});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 16,
      bottom: 100,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xCC000000),
          border: Border.all(color: const Color(0xFF00FF87), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00FF87).withOpacity(0.3),
              blurRadius: 8,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Cardinal labels
            ..._buildCardinals(),
            // Rotating needle
            Transform.rotate(
              angle: -heading * math.pi / 180,
              child: CustomPaint(
                size: const Size(48, 48),
                painter: _CompassNeedlePainter(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildCardinals() {
    return [
      Positioned(top: 4, child: _cardinalLabel('N', const Color(0xFFFF3B3B))),
      Positioned(bottom: 4, child: _cardinalLabel('S', Colors.white54)),
      Positioned(left: 4, child: _cardinalLabel('W', Colors.white54)),
      Positioned(right: 4, child: _cardinalLabel('E', Colors.white54)),
    ];
  }

  Widget _cardinalLabel(String label, Color color) => Text(
    label,
    style: TextStyle(
      color: color,
      fontSize: 9,
      fontWeight: FontWeight.bold,
      letterSpacing: 0,
    ),
  );
}

class _CompassNeedlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final northPaint = Paint()..color = const Color(0xFFFF3B3B);
    final southPaint = Paint()..color = Colors.white54;

    // North needle (red)
    final northPath = Path()
      ..moveTo(cx, cy - size.height * 0.30)
      ..lineTo(cx - 3, cy)
      ..lineTo(cx + 3, cy)
      ..close();
    canvas.drawPath(northPath, northPaint);

    // South needle (white)
    final southPath = Path()
      ..moveTo(cx, cy + size.height * 0.30)
      ..lineTo(cx - 3, cy)
      ..lineTo(cx + 3, cy)
      ..close();
    canvas.drawPath(southPath, southPaint);

    // Center dot
    canvas.drawCircle(
      Offset(cx, cy), 3,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
