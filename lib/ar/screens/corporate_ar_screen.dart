// lib/ar/screens/corporate_ar_screen.dart
// FEATURE 4: Corporate AR — Carbon Credit Visualization & ESG

import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import '../providers/ar_state.dart';
import '../models/ar_models.dart';
import '../utils/ar_math.dart';
import '../widgets/ar_compass_indicator.dart';

class CorporateARScreen extends StatefulWidget {
  final String? landId;
  final String? companyId;
  final String authToken;
  final String companyName;
  final int totalCredits;

  const CorporateARScreen({
    super.key,
    this.landId,
    this.companyId,
    required this.authToken,
    required this.companyName,
    required this.totalCredits,
  });

  @override
  State<CorporateARScreen> createState() => _CorporateARScreenState();
}

class _CorporateARScreenState extends State<CorporateARScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  CameraController? _cameraController;
  bool _cameraInitialized = false;
  late ARState _arState;
  GlobalKey _repaintKey = GlobalKey();
  late AnimationController _glowCtrl;
  late Animation<double> _glowAnim;
  bool _photoMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _arState = ARState();
    _arState.initialize(widget.authToken);
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _glowAnim = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );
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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _glowCtrl.dispose();
    _arState.dispose();
    super.dispose();
  }

  Future<void> _captureForESG() async {
    try {
      final boundary = _repaintKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('📊 ESG screenshot captured! (Gallery integration needed)'),
        backgroundColor: Color(0xFF00D4FF),
      ));
    } catch (e) {
      debugPrint('[Corporate AR] Screenshot error: $e');
    }
  }

  Color _creditHealthColor(double ndvi) {
    if (ndvi >= 0.5) return const Color(0xFF00FF87);
    if (ndvi >= 0.3) return const Color(0xFFFFD700);
    return const Color(0xFFFF3B3B);
  }

  String _creditHealthMessage(double ndvi) {
    if (ndvi >= 0.5) return 'Your credits are performing well';
    if (ndvi >= 0.3) return '⚠ Credit health declining — monitoring active';
    return '⚠ Buffer pool activated — credits protected';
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

            final ndvi = ar.nearbyPlots.isNotEmpty
                ? ar.nearbyPlots.first.ndvi.value
                : 0.6;
            final healthColor = _creditHealthColor(ndvi);
            final credits = widget.totalCredits > 0
                ? widget.totalCredits
                : (ar.nearbyPlots.isNotEmpty
                    ? ar.nearbyPlots.first.credits.total
                    : 0);
            final treeCount = (credits / 1.0).round();
            final blockchainHash = ar.nearbyPlots.isNotEmpty
                ? ar.nearbyPlots.first.credits.blockchainHash
                : '0x...';

            return RepaintBoundary(
              key: _repaintKey,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // ── Camera ─────────────────────────────────────────
                  _cameraInitialized && _cameraController != null
                      ? CameraPreview(_cameraController!)
                      : const ColoredBox(color: Color(0xFF050E1A)),

                  // ── Tree Icons floating over plot ─────────────────
                  if (ar.currentPosition != null && ar.nearbyPlots.isNotEmpty)
                    ..._buildTreeIcons(ar, treeCount, size),

                  // ── Company Credit Panel ────────────────────────────
                  _buildCreditPanel(healthColor, credits, blockchainHash, ar, ndvi),

                  // ── Compass ────────────────────────────────────────
                  ARCompassIndicator(heading: ar.compassHeading),

                  // ── Photo Mode overlay ─────────────────────────────
                  if (_photoMode)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 60,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xCC000000),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '📷  ${widget.companyName}  •  CarbonTrace',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),

                  // ── Back Button ───────────────────────────────────
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 4,
                    left: 4,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),

                  // ── Photo Mode Toggle ─────────────────────────────
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 4,
                    right: 8,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _photoMode = !_photoMode),
                      icon: Icon(
                        _photoMode ? Icons.photo_camera : Icons.photo_camera_outlined,
                        color: const Color(0xFF00D4FF),
                        size: 18,
                      ),
                      label: Text(
                        _photoMode ? 'Exit Photo' : 'Photo Mode',
                        style: const TextStyle(
                          color: Color(0xFF00D4FF),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),

                  // ── Share ESG Button ──────────────────────────────
                  Positioned(
                    bottom: 50,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: ElevatedButton.icon(
                        onPressed: _captureForESG,
                        icon: const Icon(Icons.share, size: 18),
                        label: const Text('Share to ESG Report'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00D4FF),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          elevation: 4,
                        ),
                      ),
                    ),
                  ),

                  // ── Mode Label ─────────────────────────────────────
                  Positioned(
                    bottom: 130,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xAA000000),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '🏢  CORPORATE AR  •  Carbon Visualization',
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
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCreditPanel(
    Color healthColor,
    int credits,
    String blockchainHash,
    ARState ar,
    double ndvi,
  ) {
    final hash = blockchainHash.length > 10
        ? '${blockchainHash.substring(0, 6)}...${blockchainHash.substring(blockchainHash.length - 4)}'
        : blockchainHash;

    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      left: 12,
      right: 12,
      child: AnimatedBuilder(
        animation: _glowAnim,
        builder: (_, __) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xCC000000),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: healthColor.withOpacity(_glowAnim.value * 0.8),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: healthColor.withOpacity(_glowAnim.value * 0.3),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: healthColor.withOpacity(0.15),
                      border: Border.all(color: healthColor, width: 1),
                    ),
                    child: const Icon(Icons.eco, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'YOUR CARBON CREDITS',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 10,
                            letterSpacing: 1.5,
                          ),
                        ),
                        Text(
                          widget.companyName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  '$credits CC',
                  style: TextStyle(
                    color: healthColor,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -1,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Valid until 2055 (29 years)',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.verified, color: Color(0xFF00D4FF), size: 14),
                  const SizedBox(width: 4),
                  const Text('Blockchain Verified',
                      style: TextStyle(color: Color(0xFF00D4FF), fontSize: 11)),
                  const SizedBox(width: 8),
                  Text(
                    hash,
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Health indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: healthColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _creditHealthMessage(ndvi),
                  style: TextStyle(
                    color: healthColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTreeIcons(ARState ar, int treeCount, Size size) {
    final plot = ar.nearbyPlots.first;
    // Show up to 12 tree icons distributed around plot centroid
    final count = treeCount.clamp(1, 12);
    final widgets = <Widget>[];
    for (int i = 0; i < count; i++) {
      // Distribute around centroid using offset math
      final angle = (i / count) * 2 * 3.14159;
      final offsetLat = 0.0003 * (0.3 + 0.7 * ((i % 3) / 2)) * (i.isEven ? 1 : -1);
      final offsetLng = 0.0003 * (0.3 + 0.7 * (((i + 1) % 3) / 2)) * (i % 3 == 0 ? 1 : -1);
      final lat = plot.centroid.lat + offsetLat;
      final lng = plot.centroid.lng + offsetLng;
      final pos = ar.getScreenPosition(lat, lng);
      if (pos == null) continue;

      final distance = ar.getDistance(lat, lng) ?? 300;
      final opacity = lerpOpacity(distance);

      widgets.add(Positioned(
        left: pos.dx - 16,
        top: pos.dy - 20,
        child: GestureDetector(
          onTap: () {
            showDialog(
              context: context,
              builder: (_) => AlertDialog(
                backgroundColor: const Color(0xFF0D1B2A),
                title: const Text('🌳 Tree Info',
                    style: TextStyle(color: Colors.white)),
                content: const Text(
                  '0.3 tonnes CO₂ sequestered\n\nThis tree is part of your carbon credit portfolio. It is actively sequestering carbon and contributes to your ESG goals.',
                  style: TextStyle(color: Colors.white70),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(_),
                    child: const Text('OK', style: TextStyle(color: Color(0xFF00D4FF))),
                  ),
                ],
              ),
            );
          },
          child: Opacity(
            opacity: opacity,
            child: const Text('🌳', style: TextStyle(fontSize: 24)),
          ),
        ),
      ));
    }

    // Tree count label
    if (ar.nearbyPlots.isNotEmpty) {
      final pos = ar.getScreenPosition(plot.centroid.lat, plot.centroid.lng);
      if (pos != null) {
        widgets.add(Positioned(
          left: pos.dx - 80,
          top: pos.dy + 10,
          child: Container(
            width: 160,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xCC000000),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'You funded ~$treeCount trees here',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ));
      }
    }

    return widgets;
  }
}
