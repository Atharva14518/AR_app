// lib/ar/widgets/ar_boundary_painter.dart
// Draws GPS polygon boundaries as AR overlays on camera feed

import 'package:flutter/material.dart';
import '../models/ar_models.dart';
import '../utils/ar_math.dart';

class ARBoundaryPainter extends CustomPainter {
  final List<PlotData> plots;
  final double myLat;
  final double myLng;
  final double compassHeading;
  final double screenWidth;
  final double screenHeight;
  static const double cameraFOV = 60.0;

  const ARBoundaryPainter({
    required this.plots,
    required this.myLat,
    required this.myLng,
    required this.compassHeading,
    required this.screenWidth,
    required this.screenHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final plot in plots) {
      _paintPlot(canvas, plot);
    }
  }

  void _paintPlot(Canvas canvas, PlotData plot) {
    // Paint plantation zones with zone-specific colors
    if (plot.plantationZones.isNotEmpty) {
      for (final zone in plot.plantationZones) {
        final color = zone.isPlanted
            ? const Color(0xFF00FF87)
            : const Color(0xFFFF3B3B);
        _paintPolygon(canvas, zone.polygon, color);
      }
    } else {
      // Fall back to main polygon
      _paintPolygon(canvas, plot.polygon, const Color(0xFF00FF87));
    }
  }

  void _paintPolygon(
    Canvas canvas,
    List<List<double>> polygon,
    Color lineColor,
  ) {
    if (polygon.length < 2) return;

    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Glow effect — draw same path wider with low opacity
    final glowPaint = Paint()
      ..color = lineColor.withOpacity(0.3)
      ..strokeWidth = 8.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    final path = Path();
    bool started = false;
    Offset? lastOffScreen;
    int offScreenCount = 0;

    // Convert each polygon point to screen position
    for (int i = 0; i < polygon.length; i++) {
      final pt = polygon[i];
      final lat = pt[0];
      final lng = pt[1];

      final bearing = bearingTo(myLat, myLng, lat, lng);
      final relAngle = relativeAngle(bearing, compassHeading);

      final screenPos = toScreenPosition(
        relAngle: relAngle,
        distance: haversineDistance(myLat, myLng, lat, lng),
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        cameraFOV: cameraFOV,
      );

      if (screenPos != null) {
        if (!started) {
          path.moveTo(screenPos.dx, screenPos.dy);
          started = true;
        } else {
          path.lineTo(screenPos.dx, screenPos.dy);
        }
        lastOffScreen = null;
        offScreenCount = 0;
      } else {
        offScreenCount++;
        // Draw edge arrow for off-screen points
        if (offScreenCount == 1) {
          final arrow = edgeArrowPosition(
            relativeAngle(bearingTo(myLat, myLng, lat, lng), compassHeading),
            screenWidth,
            screenHeight,
          );
          _drawEdgeArrow(
            canvas,
            Offset(arrow['x'] as double, arrow['y'] as double),
            arrow['angle'] as double,
            lineColor,
          );
        }
      }
    }

    // Close the polygon
    if (started && polygon.length > 2) {
      path.close();
    }

    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, paint);
  }

  void _drawEdgeArrow(
    Canvas canvas,
    Offset pos,
    double angle,
    Color color,
  ) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.translate(pos.dx, pos.dy);

    // Arrow triangle pointing in the direction of target
    final arrowPath = Path()
      ..moveTo(0, -12)
      ..lineTo(-8, 8)
      ..lineTo(8, 8)
      ..close();

    canvas.rotate(angle * 3.14159 / 180);
    canvas.drawPath(arrowPath, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ARBoundaryPainter oldDelegate) {
    return oldDelegate.compassHeading != compassHeading ||
        oldDelegate.myLat != myLat ||
        oldDelegate.myLng != myLng;
  }
}
