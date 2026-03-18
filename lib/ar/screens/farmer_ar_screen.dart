// lib/ar/screens/farmer_ar_screen.dart
// FEATURE 1: Farmer AR Screen — Land Boundary Mapping

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import 'dart:ui' as ui;
import '../providers/ar_state.dart';
import '../models/ar_models.dart';
import '../utils/ar_math.dart';
import '../widgets/ar_boundary_painter.dart';
import '../widgets/ar_species_tags_layer.dart';
import '../widgets/ar_plot_info_panel.dart';
import '../widgets/ar_compass_indicator.dart';

class FarmerARScreen extends StatefulWidget {
  final String? landId;
  final String authToken;

  const FarmerARScreen({
    super.key,
    this.landId,
    required this.authToken,
  });

  @override
  State<FarmerARScreen> createState() => _FarmerARScreenState();
}

class _FarmerARScreenState extends State<FarmerARScreen>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _cameraInitialized = false;
  String? _cameraError;
  GlobalKey _repaintKey = GlobalKey();
  late ARState _arState;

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
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        setState(() => _cameraError = 'No camera available');
        return;
      }
      _cameraController = CameraController(
        _cameras!.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await _cameraController!.initialize();
      if (mounted) setState(() => _cameraInitialized = true);
    } catch (e) {
      if (mounted) setState(() => _cameraError = e.toString());
    }
  }

  Future<void> _initAR() async {
    await _arState.startLocationTracking();
    _arState.startCompassTracking();
    await _arState.fetchNearbyPlots();
    _arState.startAutoRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _arState.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _cameraController?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  // ─── Capture Screenshot ────────────────────────────────────────────────────
  Future<void> _captureScreenshot() async {
    try {
      final boundary = _repaintKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      // In production: use image_gallery_saver or path_provider to save
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Screenshot captured! (Save integration needed)'),
            backgroundColor: Color(0xFF00FF87),
          ),
        );
      }
    } catch (e) {
      debugPrint('[AR] Screenshot error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _arState,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Consumer<ARState>(
          builder: (context, ar, _) {
            // Update screen size in state
            final size = MediaQuery.of(context).size;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ar.setScreenSize(size.width, size.height);
            });

            return RepaintBoundary(
              key: _repaintKey,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // ── Camera Layer ─────────────────────────────────────────
                  _buildCameraLayer(),

                  // ── AR Boundary Overlay ──────────────────────────────────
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

                  // ── Species Tags ─────────────────────────────────────────
                  if (ar.currentPosition != null && ar.nearbyPlots.isNotEmpty)
                    ARSpeciesTagsLayer(
                      tags: ar.nearbyPlots
                          .expand((p) => p.speciesTags)
                          .toList(),
                      myLat: ar.currentPosition!.lat,
                      myLng: ar.currentPosition!.lng,
                      compassHeading: ar.compassHeading,
                      screenWidth: size.width,
                      screenHeight: size.height,
                    ),

                  // ── Plot Info Panel ──────────────────────────────────────
                  if (ar.nearbyPlots.isNotEmpty)
                    ARPlotInfoPanel(
                      plot: ar.nearbyPlots.first,
                      distanceMeters: ar.currentPosition != null
                          ? ar.getDistance(
                              ar.nearbyPlots.first.centroid.lat,
                              ar.nearbyPlots.first.centroid.lng,
                            )
                          : null,
                    ),

                  // ── Offline Banner ───────────────────────────────────────
                  if (ar.isOfflineMode) _offlineBanner(ar),

                  // ── Loading Indicator ────────────────────────────────────
                  if (ar.isLoading)
                    const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(
                            color: Color(0xFF00FF87),
                            strokeWidth: 2,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Fetching AR data...',
                            style: TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),

                  // ── Error Banner ─────────────────────────────────────────
                  if (ar.error != null) _errorBanner(ar.error!),

                  // ── Compass ──────────────────────────────────────────────
                  ARCompassIndicator(heading: ar.compassHeading),

                  // ── Back Button ──────────────────────────────────────────
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 4,
                    left: 4,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new,
                          color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),

                  // ── AR Mode Label ────────────────────────────────────────
                  Positioned(
                    bottom: 140,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xAA000000),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '🌿  FARMER AR  •  Boundary View',
                          style: TextStyle(
                            color: Color(0xFF00FF87),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ── Capture Button ───────────────────────────────────────
                  Positioned(
                    bottom: 40,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: _captureScreenshot,
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xCC000000),
                            border: Border.all(
                              color: Colors.white,
                              width: 3,
                            ),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCameraLayer() {
    if (_cameraError != null) {
      return Container(
        color: const Color(0xFF0A1628),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.camera_alt, color: Colors.white38, size: 48),
              const SizedBox(height: 12),
              Text(
                'Camera unavailable\n(AR math still works)',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }
    if (!_cameraInitialized || _cameraController == null) {
      return const ColoredBox(color: Colors.black);
    }
    return CameraPreview(_cameraController!);
  }

  Widget _offlineBanner(ARState ar) {
    final ts = ar.lastFetchTime;
    final label = ts != null
        ? 'Cached: ${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}'
        : 'Offline mode';
    return Positioned(
      bottom: 130,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xCCFF8C00),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, color: Colors.white, size: 14),
            const SizedBox(width: 6),
            Text(
              'Using cached data — $label',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorBanner(String error) {
    return Positioned(
      bottom: 130,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xCCFF3B3B),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          error,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }
}
