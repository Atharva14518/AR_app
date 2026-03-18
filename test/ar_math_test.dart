// test/ar_math_test.dart
// Unit tests for CarbonTrace AR Math Utility

import 'package:flutter_test/flutter_test.dart';
import 'package:ar_core/ar/utils/ar_math.dart';

void main() {
  group('haversineDistance', () {
    test('same point returns 0', () {
      expect(haversineDistance(16.705, 74.243, 16.705, 74.243), closeTo(0, 0.001));
    });

    test('known distance Mumbai to Pune ≈ 120km', () {
      // Mumbai: 19.0760, 72.8777
      // Pune:   18.5204, 73.8567
      final dist = haversineDistance(19.0760, 72.8777, 18.5204, 73.8567);
      expect(dist, inInclusiveRange(110000, 130000)); // 110–130 km
    });

    test('short distance ~111m per 0.001 degree latitude', () {
      final dist = haversineDistance(16.000, 74.000, 16.001, 74.000);
      expect(dist, closeTo(111.1, 5));
    });
  });

  group('bearingTo', () {
    test('north returns 0', () {
      final b = bearingTo(16.000, 74.000, 16.010, 74.000);
      expect(b, closeTo(0, 1.0));
    });

    test('east returns ~90', () {
      final b = bearingTo(16.000, 74.000, 16.000, 74.010);
      expect(b, closeTo(90, 2.0));
    });

    test('south returns ~180', () {
      final b = bearingTo(16.000, 74.000, 15.990, 74.000);
      expect(b, closeTo(180, 1.0));
    });

    test('west returns ~270', () {
      final b = bearingTo(16.000, 74.000, 16.000, 73.990);
      expect(b, closeTo(270, 2.0));
    });

    test('result is always in range 0-360', () {
      for (int i = 0; i < 36; i++) {
        final lat2 = 16.000 + (i % 5) * 0.001;
        final lng2 = 74.000 + (i % 7 - 3) * 0.001;
        final b = bearingTo(16.000, 74.000, lat2, lng2);
        expect(b, inInclusiveRange(0, 360));
      }
    });
  });

  group('relativeAngle', () {
    test('same bearing as heading = 0', () {
      expect(relativeAngle(90, 90), closeTo(0, 0.001));
    });

    test('target 30° right of heading', () {
      expect(relativeAngle(120, 90), closeTo(30, 0.001));
    });

    test('target 30° left of heading', () {
      expect(relativeAngle(60, 90), closeTo(-30, 0.001));
    });

    test('wraps correctly near 0/360 boundary', () {
      final angle = relativeAngle(10, 350);
      expect(angle, closeTo(20, 0.1));
    });

    test('wraps correctly for big negative', () {
      final angle = relativeAngle(350, 10);
      expect(angle, closeTo(-20, 0.1));
    });

    test('result is always in -180 to +180', () {
      for (int bearing = 0; bearing < 360; bearing += 15) {
        for (int heading = 0; heading < 360; heading += 15) {
          final a = relativeAngle(bearing.toDouble(), heading.toDouble());
          expect(a, inInclusiveRange(-180, 180));
        }
      }
    });
  });

  group('toScreenPosition', () {
    const screenWidth = 390.0;
    const screenHeight = 844.0;

    test('directly ahead (relAngle=0) = center of screen', () {
      final pos = toScreenPosition(
        relAngle: 0,
        distance: 100,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );
      expect(pos, isNotNull);
      expect(pos!.dx, closeTo(screenWidth / 2, 1));
      expect(pos.dy, closeTo(screenHeight * 0.4, 1));
    });

    test('too far left returns null', () {
      final pos = toScreenPosition(
        relAngle: -45,
        distance: 100,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );
      expect(pos, isNull);
    });

    test('too far right returns null', () {
      final pos = toScreenPosition(
        relAngle: 45,
        distance: 100,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );
      expect(pos, isNull);
    });

    test('x is proportional to relAngle within FOV', () {
      final left = toScreenPosition(
        relAngle: -20,
        distance: 100,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );
      final right = toScreenPosition(
        relAngle: 20,
        distance: 100,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );
      expect(left, isNotNull);
      expect(right, isNotNull);
      expect(left!.dx, lessThan(screenWidth / 2));
      expect(right!.dx, greaterThan(screenWidth / 2));
    });
  });

  group('lerpOpacity', () {
    test('distance 0 → 1.0', () {
      expect(lerpOpacity(0), closeTo(1.0, 0.001));
    });

    test('distance 50 → 1.0', () {
      expect(lerpOpacity(50), closeTo(1.0, 0.001));
    });

    test('distance 300+ → 0.4', () {
      expect(lerpOpacity(300), closeTo(0.4, 0.001));
      expect(lerpOpacity(500), closeTo(0.4, 0.001));
    });

    test('distance 175 → ~0.7 (midpoint)', () {
      expect(lerpOpacity(175), closeTo(0.7, 0.05));
    });

    test('result always in 0.4-1.0 range', () {
      for (int d = 0; d <= 1000; d += 25) {
        final o = lerpOpacity(d.toDouble());
        expect(o, inInclusiveRange(0.4, 1.0));
      }
    });
  });

  group('polygonCentroid', () {
    test('empty polygon returns 0,0', () {
      final c = polygonCentroid([]);
      expect(c['lat'], closeTo(0, 0.001));
      expect(c['lng'], closeTo(0, 0.001));
    });

    test('square centroid is average', () {
      final c = polygonCentroid([
        [16.0, 74.0],
        [16.0, 74.1],
        [16.1, 74.1],
        [16.1, 74.0],
      ]);
      expect(c['lat'], closeTo(16.05, 0.001));
      expect(c['lng'], closeTo(74.05, 0.001));
    });
  });
}
