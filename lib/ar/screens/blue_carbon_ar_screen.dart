// lib/ar/screens/blue_carbon_ar_screen.dart
// FEATURE 3: Blue Carbon AR — Ecosystem Analysis & NDVI Heatmap

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../providers/ar_state.dart';
import '../models/ar_models.dart';
import '../utils/ar_math.dart';
import '../widgets/ar_boundary_painter.dart';
import '../widgets/ar_compass_indicator.dart';
import '../widgets/ar_plot_info_panel.dart';

class BlueCarbonARScreen extends StatefulWidget {
  final String? landId;
  final String authToken;

  const BlueCarbonARScreen({
    super.key,
    this.landId,
    required this.authToken,
  });

  @override
  State<BlueCarbonARScreen> createState() => _BlueCarbonARScreenState();
}

class _BlueCarbonARScreenState extends State<BlueCarbonARScreen>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  bool _cameraInitialized = false;
  late ARState _arState;
  List<NdviTimelinePoint> _timeline = [];
  bool _timelineExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _arState = ARState();
    _arState.initialize(widget.authToken);
    _initCamera();
    _initAR();
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) return;
      _cameraController = CameraController(cams.first, ResolutionPreset.high, enableAudio: false);
      await _cameraController!.initialize();
      if (mounted) setState(() => _cameraInitialized = true);
    } catch (_) {}
  }

  Future<void> _initAR() async {
    await _arState.startLocationTracking();
    _arState.startCompassTracking();
    await _arState.fetchNearbyPlots();
    _arState.startAutoRefresh();
    if (_arState.nearbyPlots.isNotEmpty || widget.landId != null) {
      final landId = widget.landId ?? _arState.nearbyPlots.first.landId;
      _fetchTimeline(landId);
    }
  }

  Future<void> _fetchTimeline(String landId) async {
    try {
      final res = await http.get(
        Uri.parse('http://10.0.2.2:5001/api/ar/plot/$landId/health-timeline'),
        headers: {'Authorization': 'Bearer ${widget.authToken}'},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as List<dynamic>;
        setState(() {
          _timeline = data
              .map((d) => NdviTimelinePoint.fromJson(d as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _arState.dispose();
    super.dispose();
  }

  Color _speciesColor(String? species) {
    final s = (species ?? '').toLowerCase();
    if (s.contains('red')) return const Color(0xFFFF6B6B);
    if (s.contains('black')) return const Color(0xFF4A4A4A);
    if (s.contains('white')) return const Color(0xFFF5F5F5);
    if (s.contains('seagrass')) return const Color(0xFF00D4FF);
    return const Color(0xFF00FF87);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _arState,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Consumer<ARState>(
          builder: (context, ar, _) {
            final size = MediaQuery.of(context).size;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ar.setScreenSize(size.width, size.height);
            });

            return Stack(
              fit: StackFit.expand,
              children: [
                // ── Camera ─────────────────────────────────────────────
                _cameraInitialized && _cameraController != null
                    ? CameraPreview(_cameraController!)
                    : const ColoredBox(color: Color(0xFF040D1A)),

                // ── NDVI Heatmap Layer ─────────────────────────────────
                if (ar.nearbyPlots.isNotEmpty && ar.currentPosition != null)
                  RepaintBoundary(
                    child: CustomPaint(
                      size: size,
                      painter: _NDVIHeatmapPainter(
                        plots: ar.nearbyPlots,
                        myLat: ar.currentPosition!.lat,
                        myLng: ar.currentPosition!.lng,
                        compassHeading: ar.compassHeading,
                      ),
                    ),
                  ),

                // ── Species Distribution Boundaries ────────────────────
                if (ar.currentPosition != null && ar.nearbyPlots.isNotEmpty)
                  ..._buildSpeciesLabels(ar, size),

                // ── Tidal Zone Indicator ───────────────────────────────
                _buildTidalZoneIndicator(),

                // ── Drone Path Overlay ─────────────────────────────────
                if (ar.nearbyPlots.isNotEmpty && ar.currentPosition != null)
                  RepaintBoundary(
                    child: CustomPaint(
                      size: size,
                      painter: _DronePathPainter(
                        plot: ar.nearbyPlots.first,
                        myLat: ar.currentPosition!.lat,
                        myLng: ar.currentPosition!.lng,
                        compassHeading: ar.compassHeading,
                        screenWidth: size.width,
                        screenHeight: size.height,
                      ),
                    ),
                  ),

                // ── Plot Info Panel ────────────────────────────────────
                if (ar.nearbyPlots.isNotEmpty)
                  ARPlotInfoPanel(
                    plot: ar.nearbyPlots.first,
                    distanceMeters: ar.currentPosition != null
                        ? ar.getDistance(ar.nearbyPlots.first.centroid.lat, ar.nearbyPlots.first.centroid.lng)
                        : null,
                  ),

                // ── Compass ────────────────────────────────────────────
                ARCompassIndicator(heading: ar.compassHeading),

                // ── NDVI Timeline Panel (bottom drawer) ────────────────
                _buildTimelinePanel(),

                // ── Back ───────────────────────────────────────────────
                Positioned(
                  top: MediaQuery.of(context).padding.top + 4,
                  left: 4,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),

                // ── Mode Label ─────────────────────────────────────────
                Positioned(
                  bottom: _timelineExpanded ? 280 : 100,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xAA000022),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '🌊  BLUE CARBON AR  •  Ecosystem Analysis',
                        style: TextStyle(
                          color: Color(0xFF00D4FF),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildSpeciesLabels(ARState ar, Size size) {
    final widgets = <Widget>[];
    for (final plot in ar.nearbyPlots) {
      for (final zone in plot.plantationZones) {
        if (zone.species == null) continue;
        final centroid = polygonCentroid(zone.polygon);
        final pos = ar.getScreenPosition(centroid['lat']!, centroid['lng']!);
        if (pos == null) continue;
        final color = _speciesColor(zone.species);
        widgets.add(
          Positioned(
            left: pos.dx - 50,
            top: pos.dy - 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: color, width: 1.5),
              ),
              child: Text(
                zone.species!,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildTidalZoneIndicator() {
    return Positioned(
      top: 140,
      right: 12,
      child: Container(
        width: 110,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xCC000000),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tidal Zones',
                style: TextStyle(color: Colors.white54, fontSize: 9, letterSpacing: 1)),
            const SizedBox(height: 6),
            _tidalRow('Above High Tide', const Color(0xFF00FF87)),
            _tidalRow('Intertidal', const Color(0xFF00D4FF)),
            _tidalRow('Below Low Tide', const Color(0xFFFF3B3B)),
          ],
        ),
      ),
    );
  }

  Widget _tidalRow(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(
            width: 10, height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.8),
            ),
          ),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: color, fontSize: 9)),
        ],
      ),
    );
  }

  Widget _buildTimelinePanel() {
    final double panelHeight = _timelineExpanded ? 260 : 48;
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: GestureDetector(
        onTap: () => setState(() => _timelineExpanded = !_timelineExpanded),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: panelHeight,
          decoration: const BoxDecoration(
            color: Color(0xEE000000),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: Color(0xFF00D4FF), width: 1)),
          ),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF00D4FF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                '📈  NDVI Health Timeline',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (_timelineExpanded) ...[
                const SizedBox(height: 8),
                if (_timeline.isNotEmpty)
                  _buildNdviSummary()
                else
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Loading timeline...', style: TextStyle(color: Colors.white38)),
                  ),
                if (_timeline.isNotEmpty)
                  Expanded(child: _buildLineChart()),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNdviSummary() {
    if (_timeline.length < 2) return const SizedBox.shrink();
    final first = _timeline.first.ndvi;
    final last = _timeline.last.ndvi;
    final change = ((last - first) / first * 100).toStringAsFixed(0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        '${_timeline.first.date}: ${first.toStringAsFixed(2)} → Today: ${last.toStringAsFixed(2)} (+$change%)',
        style: const TextStyle(color: Color(0xFF00FF87), fontSize: 12),
      ),
    );
  }

  Widget _buildLineChart() {
    if (_timeline.isEmpty) return const SizedBox.shrink();
    final spots = _timeline.asMap().entries.map((e) =>
        FlSpot(e.key.toDouble(), e.value.ndvi)).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: LineChart(LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 32,
              getTitlesWidget: (v, _) => Text(v.toStringAsFixed(1),
                style: const TextStyle(color: Colors.white38, fontSize: 9))),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 20,
              getTitlesWidget: (v, _) {
                final idx = v.toInt();
                if (idx < 0 || idx >= _timeline.length) return const SizedBox.shrink();
                return Text(_timeline[idx].date.substring(0, 7),
                  style: const TextStyle(color: Colors.white38, fontSize: 8));
              }),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: const Color(0xFF00FF87),
            barWidth: 2.5,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: const Color(0xFF00FF87).withOpacity(0.15),
            ),
          ),
        ],
      )),
    );
  }
}

// NDVI Heatmap Painter
class _NDVIHeatmapPainter extends CustomPainter {
  final List<PlotData> plots;
  final double myLat;
  final double myLng;
  final double compassHeading;

  const _NDVIHeatmapPainter({
    required this.plots,
    required this.myLat,
    required this.myLng,
    required this.compassHeading,
  });

  Color _ndviColor(double val) {
    if (val >= 0.6) return const Color(0x6600FF87);
    if (val >= 0.3) return const Color(0x66FFD700);
    return const Color(0x66FF3B3B);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final plot in plots) {
      final color = _ndviColor(plot.ndvi.value);
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;

      // Convert polygon to screen path and fill
      final path = Path();
      bool started = false;
      for (final pt in plot.polygon) {
        final bearing = bearingTo(myLat, myLng, pt[0], pt[1]);
        final relAngle = relativeAngle(bearing, compassHeading);
        final dist = haversineDistance(myLat, myLng, pt[0], pt[1]);
        final pos = toScreenPosition(
          relAngle: relAngle, distance: dist,
          screenWidth: size.width, screenHeight: size.height,
        );
        if (pos == null) continue;
        if (!started) { path.moveTo(pos.dx, pos.dy); started = true; }
        else { path.lineTo(pos.dx, pos.dy); }
      }
      if (started) { path.close(); canvas.drawPath(path, paint); }
    }
  }

  @override
  bool shouldRepaint(covariant _NDVIHeatmapPainter old) =>
      old.compassHeading != compassHeading;
}

// Drone Path Painter — dashed cyan grid over plot
class _DronePathPainter extends CustomPainter {
  final PlotData plot;
  final double myLat;
  final double myLng;
  final double compassHeading;
  final double screenWidth;
  final double screenHeight;

  const _DronePathPainter({
    required this.plot,
    required this.myLat,
    required this.myLng,
    required this.compassHeading,
    required this.screenWidth,
    required this.screenHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (plot.polygon.length < 3) return;

    // Find bounding box of polygon in screen space
    final List<Offset> screenPts = [];
    for (final pt in plot.polygon) {
      final bearing = bearingTo(myLat, myLng, pt[0], pt[1]);
      final relAngle = relativeAngle(bearing, compassHeading);
      final dist = haversineDistance(myLat, myLng, pt[0], pt[1]);
      final pos = toScreenPosition(
        relAngle: relAngle, distance: dist,
        screenWidth: screenWidth, screenHeight: screenHeight,
      );
      if (pos != null) screenPts.add(pos);
    }
    if (screenPts.length < 2) return;

    final paint = Paint()
      ..color = const Color(0xAA00D4FF)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    // Draw horizontal dashed scan lines
    final minY = screenPts.map((p) => p.dy).reduce((a, b) => a < b ? a : b);
    final maxY = screenPts.map((p) => p.dy).reduce((a, b) => a > b ? a : b);
    final minX = screenPts.map((p) => p.dx).reduce((a, b) => a < b ? a : b);
    final maxX = screenPts.map((p) => p.dx).reduce((a, b) => a > b ? a : b);

    for (double y = minY; y <= maxY; y += 20) {
      _drawDashedLine(canvas, Offset(minX, y), Offset(maxX, y), paint);
    }

    // Label
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '⟶ Scan this area next',
        style: TextStyle(color: Color(0xFF00D4FF), fontSize: 11, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, Offset(minX, minY - 18));
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    const dashLength = 8.0;
    const gapLength = 5.0;
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final len = (dx * dx + dy * dy);
    if (len == 0) return;
    final total = len < 1 ? 1.0 : (dx * dx + dy * dy);
    final segments = (total / ((dashLength + gapLength) * (dashLength + gapLength))).ceil();
    double t = 0;
    final tStep = dashLength / (end - start).distance;
    final gStep = gapLength / (end - start).distance;
    while (t < 1) {
      canvas.drawLine(
        Offset(start.dx + dx * t, start.dy + dy * t),
        Offset(start.dx + dx * (t + tStep).clamp(0, 1),
               start.dy + dy * (t + tStep).clamp(0, 1)),
        paint,
      );
      t += tStep + gStep;
    }
  }

  @override
  bool shouldRepaint(covariant _DronePathPainter old) =>
      old.compassHeading != compassHeading;
}
