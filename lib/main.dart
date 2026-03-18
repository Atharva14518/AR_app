// lib/main.dart
// CarbonTrace AR Module — Entry Point

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'ar/screens/farmer_ar_screen.dart';
import 'ar/screens/gov_ar_screen.dart';
import 'ar/screens/blue_carbon_ar_screen.dart';
import 'ar/screens/corporate_ar_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CarbonTraceARApp());
}

class CarbonTraceARApp extends StatelessWidget {
  const CarbonTraceARApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CarbonTrace AR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00FF87),
          secondary: Color(0xFF00D4FF),
          surface: Color(0xFF0D1B2A),
          background: Color(0xFF050E1A),
        ),
        scaffoldBackgroundColor: const Color(0xFF050E1A),
        fontFamily: 'Inter',
        useMaterial3: true,
      ),
      home: const ARLauncherScreen(),
    );
  }
}

/// AR Launcher — permission request + mode selector
class ARLauncherScreen extends StatefulWidget {
  const ARLauncherScreen({super.key});

  @override
  State<ARLauncherScreen> createState() => _ARLauncherScreenState();
}

class _ARLauncherScreenState extends State<ARLauncherScreen> {
  bool _permissionsGranted = false;
  bool _checking = true;

  // Demo token — replace with real auth flow in production
  static const String _demoToken = 'demo-jwt-token';

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final camera = await Permission.camera.request();
    final location = await Permission.locationWhenInUse.request();
    if (mounted) {
      setState(() {
        _permissionsGranted =
            camera.isGranted && location.isGranted;
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050E1A),
      body: SafeArea(
        child: _checking
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF00FF87)),
                    SizedBox(height: 16),
                    Text(
                      'Requesting permissions...',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              )
            : !_permissionsGranted
                ? _buildPermissionDenied()
                : _buildLauncher(),
      ),
    );
  }

  Widget _buildPermissionDenied() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography, color: Colors.white38, size: 56),
            const SizedBox(height: 16),
            const Text(
              'Camera & Location Required',
              style: TextStyle(
                  color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'AR features need camera access and GPS location to overlay land boundary data.',
              style: TextStyle(color: Colors.white54),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: openAppSettings,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00FF87),
                foregroundColor: Colors.black,
              ),
              child: const Text('Open Settings'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLauncher() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00FF87), Color(0xFF00D4FF)],
                  ),
                ),
                child: const Icon(Icons.view_in_ar, color: Colors.black, size: 24),
              ),
              const SizedBox(width: 12),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('CarbonTrace AR',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold)),
                  Text('Location-Based AR Module',
                      style: TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 32),
          const Text('Select AR Mode',
              style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  letterSpacing: 1.5)),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [
                _arModeCard(
                  icon: '🌿',
                  title: 'Farmer AR',
                  subtitle: 'Land Boundary Mapping',
                  description:
                      'View GPS plot boundaries, species tags, and carbon credits overlaid on live camera',
                  color: const Color(0xFF00FF87),
                  onTap: () => _launch(FarmerARScreen(authToken: _demoToken)),
                ),
                const SizedBox(height: 12),
                _arModeCard(
                  icon: '🏛️',
                  title: 'Government AR',
                  subtitle: 'Field Inspection & Verification',
                  description:
                      'Verify plantation zones, detect NDVI mismatches, submit on-chain verification notes',
                  color: const Color(0xFF00D4FF),
                  onTap: () => _launch(GovARScreen(authToken: _demoToken)),
                ),
                const SizedBox(height: 12),
                _arModeCard(
                  icon: '🌊',
                  title: 'Blue Carbon AR',
                  subtitle: 'Ecosystem Analysis',
                  description:
                      'NDVI heatmap, species distribution, health timeline, and drone path overlay',
                  color: const Color(0xFF00A8FF),
                  onTap: () => _launch(BlueCarbonARScreen(authToken: _demoToken)),
                ),
                const SizedBox(height: 12),
                _arModeCard(
                  icon: '🏢',
                  title: 'Corporate AR',
                  subtitle: 'Carbon Credit Visualization',
                  description:
                      'View funded trees, credit health, ESG photo mode — powered by blockchain verification',
                  color: const Color(0xFFFFD700),
                  onTap: () => _launch(CorporateARScreen(
                    authToken: _demoToken,
                    companyName: 'Demo Corp',
                    totalCredits: 1240,
                  )),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _arModeCard({
    required String icon,
    required String title,
    required String subtitle,
    required String description,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1B2A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: color.withOpacity(0.3),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Text(icon, style: const TextStyle(fontSize: 32)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: color,
                          fontSize: 15,
                          fontWeight: FontWeight.bold)),
                  Text(subtitle,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 11)),
                  const SizedBox(height: 4),
                  Text(description,
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 11),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: color, size: 14),
          ],
        ),
      ),
    );
  }

  void _launch(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }
}
