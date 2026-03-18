// lib/ar/utils/ar_math.dart
// CarbonTrace AR Math Utility — GPS + Compass calculations
// Converts real-world GPS coordinates to screen pixel positions

import 'dart:math' as math;
import 'package:flutter/painting.dart';

/// ─── 1. Haversine Distance ──────────────────────────────────────────────────
/// Returns distance in meters between two GPS coordinates
double haversineDistance(
  double lat1, double lon1,
  double lat2, double lon2,
) {
  const double R = 6371000; // Earth radius in meters
  final double phi1 = lat1 * math.pi / 180;
  final double phi2 = lat2 * math.pi / 180;
  final double dPhi = (lat2 - lat1) * math.pi / 180;
  final double dLambda = (lon2 - lon1) * math.pi / 180;

  final double a = math.sin(dPhi / 2) * math.sin(dPhi / 2) +
      math.cos(phi1) * math.cos(phi2) *
          math.sin(dLambda / 2) * math.sin(dLambda / 2);
  final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

  return R * c;
}

/// ─── 2. Bearing To ─────────────────────────────────────────────────────────
/// Returns compass bearing (0–360°) from phone position to target GPS point
double bearingTo(
  double myLat, double myLon,
  double targetLat, double targetLon,
) {
  final double lat1 = myLat * math.pi / 180;
  final double lat2 = targetLat * math.pi / 180;
  final double dLon = (targetLon - myLon) * math.pi / 180;

  final double y = math.sin(dLon) * math.cos(lat2);
  final double x = math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLon);

  double bearing = math.atan2(y, x) * 180 / math.pi;
  bearing = (bearing + 360) % 360; // Normalize to 0–360
  return bearing;
}

/// ─── 3. Relative Angle ─────────────────────────────────────────────────────
/// Returns how many degrees left (negative) or right (positive) of center
/// the target is, relative to the phone's heading direction.
double relativeAngle(double bearing, double phoneHeading) {
  double angle = bearing - phoneHeading;
  // Normalize to -180 to +180
  while (angle > 180) { angle -= 360; }
  while (angle < -180) { angle += 360; }
  return angle;
}

/// ─── 4. To Screen Position ─────────────────────────────────────────────────
/// Converts a bearing + distance to an Offset (x, y) pixel on screen.
/// Returns null if the target is outside the camera's horizontal FOV.
Offset? toScreenPosition({
  required double relAngle,
  required double distance,
  required double screenWidth,
  required double screenHeight,
  double cameraFOV = 60.0,
}) {
  final double halfFOV = cameraFOV / 2;

  // Off screen — don't render
  if (relAngle < -halfFOV || relAngle > halfFOV) return null;

  // Map angle to x pixel position
  final double x = (relAngle / halfFOV) * (screenWidth / 2) + (screenWidth / 2);

  // Y position: fixed at 40% height (middle), adjusted slightly for tilt
  // Clamp to visible screen area
  final double y = screenHeight * 0.4;

  return Offset(x.clamp(0, screenWidth), y.clamp(0, screenHeight));
}

/// ─── 5. Lerp Opacity ───────────────────────────────────────────────────────
/// Returns opacity 0.4–1.0 based on distance.
/// Far (>300m) → 0.4 opacity; Close (<50m) → 1.0 opacity
double lerpOpacity(double distanceMeters) {
  const double closeRange = 50.0;
  const double farRange = 300.0;

  if (distanceMeters <= closeRange) return 1.0;
  if (distanceMeters >= farRange) return 0.4;

  // Linear interpolation
  final double t = (distanceMeters - closeRange) / (farRange - closeRange);
  return 1.0 - (t * 0.6); // 1.0 → 0.4
}

/// ─── 6. Distance-based Scale ───────────────────────────────────────────────
/// Returns scale factor 0.5–1.0 based on distance.
/// Close objects appear bigger in AR.
double distanceScale(double distanceMeters) {
  if (distanceMeters <= 20) return 1.0;
  if (distanceMeters >= 500) return 0.4;
  final double t = (distanceMeters - 20) / (500 - 20);
  return 1.0 - (t * 0.6);
}

/// ─── 7. NDVI Status Color ─────────────────────────────────────────────────
/// Returns hex color string based on NDVI value
String ndviStatusColor(double ndvi) {
  if (ndvi >= 0.6) return '#00FF87'; // Healthy green
  if (ndvi >= 0.3) return '#FFD700'; // At-risk amber
  return '#FF3B3B';                  // Critical red
}

/// Returns text label for NDVI value
String ndviStatusLabel(double ndvi) {
  if (ndvi >= 0.6) return 'Healthy';
  if (ndvi >= 0.3) return 'At Risk';
  return 'Critical';
}

/// ─── 8. Centroid from Polygon ──────────────────────────────────────────────
/// Calculates centroid lat/lng from a polygon coordinate list
Map<String, double> polygonCentroid(List<List<double>> polygon) {
  if (polygon.isEmpty) return {'lat': 0, 'lng': 0};
  double lat = 0, lng = 0;
  for (final point in polygon) {
    lat += point[0];
    lng += point[1];
  }
  return {'lat': lat / polygon.length, 'lng': lng / polygon.length};
}

/// ─── 9. Edge Arrow Position ────────────────────────────────────────────────
/// When a target is off-screen, returns position on screen edge with angle
/// for an arrow pointing toward the target direction
Map<String, dynamic> edgeArrowPosition(
  double relAngle,
  double screenWidth,
  double screenHeight,
) {
  // Clamp to screen edges
  double x, y;
  const double edgePadding = 40.0;

  if (relAngle < -30) {
    // Left edge
    x = edgePadding;
    y = screenHeight * 0.5;
  } else {
    // Right edge
    x = screenWidth - edgePadding;
    y = screenHeight * 0.5;
  }

  return {
    'x': x,
    'y': y,
    'angle': relAngle.clamp(-90.0, 90.0),
  };
}
