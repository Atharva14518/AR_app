// lib/ar/screens/gov_ar_screen.dart
// FEATURE 2: Government AR Screen — Field Inspection + Verification

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../providers/ar_state.dart';
import '../models/ar_models.dart';
import '../utils/ar_math.dart';
import '../widgets/ar_boundary_painter.dart';
import '../widgets/ar_species_tags_layer.dart';
import '../widgets/ar_plot_info_panel.dart';
import '../widgets/ar_compass_indicator.dart';
import '../services/ar_cache_service.dart';

class GovARScreen extends StatefulWidget {
  final String? landId;
  final String authToken;

  const GovARScreen({
    super.key,
    this.landId,
    required this.authToken,
  });

  @override
  State<GovARScreen> createState() => _GovARScreenState();
}

class _GovARScreenState extends State<GovARScreen>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  bool _cameraInitialized = false;
  late ARState _arState;

  // Verification state
  int _verifiedCount = 0;
  int _pendingCount = 0;
  int _flaggedCount = 0;
  PlantationZone? _activeVerificationZone;
  PlotData? _activePlot;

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
    if (_arState.nearbyPlots.isNotEmpty) {
      _activePlot = _arState.nearbyPlots.first;
      _pendingCount = _activePlot!.plantationZones.length;
      setState(() {});
    }
    _arState.startAutoRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _arState.dispose();
    super.dispose();
  }

  // ─── Check if zone has NDVI mismatch ──────────────────────────────────────
  bool _isMismatch(PlantationZone zone, double ndviValue) {
    return zone.isPlanted && ndviValue < 0.2;
  }

  // ─── Submit Verification Note ──────────────────────────────────────────────
  Future<void> _submitVerification(
    PlotData plot,
    PlantationZone zone,
    String note,
  ) async {
    final payload = {
      'land_id': plot.landId,
      'note': note,
      'gps_lat': _arState.currentPosition?.lat ?? 0,
      'gps_lng': _arState.currentPosition?.lng ?? 0,
    };
    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:5001/api/ar/verification-note'),
        headers: {
          'Authorization': 'Bearer ${widget.authToken}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          _verifiedCount++;
          _pendingCount = (_pendingCount - 1).clamp(0, 999);
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('✓ Verification submitted on-chain'),
            backgroundColor: Color(0xFF00FF87),
          ));
        }
      }
    } catch (e) {
      // Queue offline
      await ARCacheService.queueVerificationNote(payload);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Queued offline — will sync when connected'),
          backgroundColor: Color(0xFFFF8C00),
        ));
      }
    }
  }

  // ─── Verification Sheet ──────────────────────────────────────────────────
  void _showVerificationSheet(PlotData plot, PlantationZone zone) {
    final textCtrl = TextEditingController();
    final ndvi = plot.ndvi.value;
    final mismatch = _isMismatch(zone, ndvi);

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0D1B2A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20, right: 20, top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.fact_check, color: Color(0xFF00D4FF)),
                const SizedBox(width: 8),
                Text(
                  'Verify Zone — ${zone.species ?? 'Unknown species'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // NDVI Check
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: mismatch
                    ? const Color(0x33FF3B3B)
                    : const Color(0x3300FF87),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: mismatch
                      ? const Color(0xFFFF3B3B)
                      : const Color(0xFF00FF87),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    mismatch ? Icons.warning : Icons.check_circle,
                    color: mismatch
                        ? const Color(0xFFFF3B3B)
                        : const Color(0xFF00FF87),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mismatch
                              ? '⚠ No Growth Detected'
                              : '✓ NDVI Confirms Growth',
                          style: TextStyle(
                            color: mismatch
                                ? const Color(0xFFFF3B3B)
                                : const Color(0xFF00FF87),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Current NDVI: ${ndvi.toStringAsFixed(3)}${mismatch ? " — Below 0.2 threshold" : ""}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Enter field verification note...',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF1A2A3A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _submitVerification(plot, zone, textCtrl.text);
                },
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Submit Verification On-Chain'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00D4FF),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
                // ── Camera ─────────────────────────────────────────────────
                _cameraInitialized && _cameraController != null
                    ? CameraPreview(_cameraController!)
                    : const ColoredBox(color: Color(0xFF0A1628)),

                // ── AR Boundaries with Mismatch Highlights ──────────────────
                if (ar.currentPosition != null && ar.nearbyPlots.isNotEmpty)
                  RepaintBoundary(
                    child: CustomPaint(
                      size: size,
                      painter: ARBoundaryPainter(
                        plots: ar.nearbyPlots,
                        myLat: ar.currentPosition!.lat,
                        myLng: ar.currentPosition!.lng,
                        compassHeading: ar.compassHeading,
                        screenWidth: size.width,
                        screenHeight: size.height,
                      ),
                    ),
                  ),

                // ── Mismatch Warning Labels ───────────────────────────────
                if (ar.nearbyPlots.isNotEmpty && ar.currentPosition != null)
                  ..._buildMismatchWarnings(ar, size),

                // ── Verify Buttons per Zone ───────────────────────────────
                if (ar.nearbyPlots.isNotEmpty && ar.currentPosition != null)
                  ..._buildVerifyButtons(ar, size),

                // ── Species Tags ──────────────────────────────────────────
                if (ar.currentPosition != null && ar.nearbyPlots.isNotEmpty)
                  ARSpeciesTagsLayer(
                    tags: ar.nearbyPlots.expand((p) => p.speciesTags).toList(),
                    myLat: ar.currentPosition!.lat,
                    myLng: ar.currentPosition!.lng,
                    compassHeading: ar.compassHeading,
                    screenWidth: size.width,
                    screenHeight: size.height,
                  ),

                // ── Plot Info Panel ────────────────────────────────────────
                if (ar.nearbyPlots.isNotEmpty)
                  ARPlotInfoPanel(
                    plot: ar.nearbyPlots.first,
                    distanceMeters: ar.currentPosition != null
                        ? ar.getDistance(ar.nearbyPlots.first.centroid.lat, ar.nearbyPlots.first.centroid.lng)
                        : null,
                  ),

                // ── Verification Status Banner ─────────────────────────────
                _buildVerificationStatus(ar),

                // ── Compass ───────────────────────────────────────────────
                ARCompassIndicator(heading: ar.compassHeading),

                // ── Back ──────────────────────────────────────────────────
                Positioned(
                  top: MediaQuery.of(context).padding.top + 4,
                  left: 4,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),

                // ── Mode Label ────────────────────────────────────────────
                Positioned(
                  bottom: 30,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xAA001529),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '🏛️  GOVERNMENT AR  •  Field Inspection',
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

  List<Widget> _buildMismatchWarnings(ARState ar, Size size) {
    final widgets = <Widget>[];
    for (final plot in ar.nearbyPlots) {
      for (final zone in plot.plantationZones) {
        if (!_isMismatch(zone, plot.ndvi.value)) continue;
        final centroid = polygonCentroid(zone.polygon);
        final pos = ar.getScreenPosition(centroid['lat']!, centroid['lng']!);
        if (pos == null) continue;
        widgets.add(
          Positioned(
            left: pos.dx - 60,
            top: pos.dy - 40,
            child: _PulsingWarningBadge(),
          ),
        );
      }
    }
    return widgets;
  }

  List<Widget> _buildVerifyButtons(ARState ar, Size size) {
    final widgets = <Widget>[];
    for (final plot in ar.nearbyPlots) {
      for (int i = 0; i < plot.plantationZones.length; i++) {
        final zone = plot.plantationZones[i];
        final centroid = polygonCentroid(zone.polygon);
        final pos = ar.getScreenPosition(centroid['lat']!, centroid['lng']!);
        if (pos == null) continue;
        widgets.add(
          Positioned(
            left: pos.dx - 40,
            top: pos.dy + 20,
            child: GestureDetector(
              onTap: () => _showVerificationSheet(plot, zone),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF00D4FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Verify Zone',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildVerificationStatus(ARState ar) {
    return Positioned(
      bottom: 70,
      left: 12,
      right: 12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xCC000000),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF00D4FF).withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _statusChip('$_verifiedCount', 'Verified', const Color(0xFF00FF87)),
            _statusChip('$_pendingCount', 'Pending', const Color(0xFF00D4FF)),
            _statusChip('$_flaggedCount', 'Flagged', const Color(0xFFFF3B3B)),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String count, String label, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(count, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label, style: TextStyle(color: color.withOpacity(0.8), fontSize: 10)),
      ],
    );
  }
}

// Pulsing red warning badge for mismatch zones
class _PulsingWarningBadge extends StatefulWidget {
  @override
  State<_PulsingWarningBadge> createState() => _PulsingWarningBadgeState();
}

class _PulsingWarningBadgeState extends State<_PulsingWarningBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))
      ..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.5, end: 1.0).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Opacity(
        opacity: _anim.value,
        child: Container(
          width: 120,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xCCFF3B3B),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFFF3B3B), width: 2),
          ),
          child: const Text(
            '⚠ No Growth Detected',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
