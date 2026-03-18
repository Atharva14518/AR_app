// lib/ar/providers/ar_state.dart
// CarbonTrace AR State Management (Provider)

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:http/http.dart' as http;
import '../models/ar_models.dart';
import '../utils/ar_math.dart';
import '../services/ar_cache_service.dart';

// Update this to your backend URL
const String kBackendUrl = 'http://10.0.2.2:5001'; // Android emulator
// const String kBackendUrl = 'http://localhost:5001'; // iOS simulator

class ARState extends ChangeNotifier {
  // ─── State ─────────────────────────────────────────────────────────────────
  PhonePosition? currentPosition;
  double compassHeading = 0.0;
  List<PlotData> nearbyPlots = [];
  bool isLoading = false;
  String? error;
  bool isOfflineMode = false;
  DateTime? lastFetchTime;
  String? authToken;

  // Screen dimensions cache
  double _screenWidth = 0;
  double _screenHeight = 0;

  // Active subscriptions
  StreamSubscription<Position>? _positionSub;
  StreamSubscription<CompassEvent>? _compassSub;
  Timer? _refreshTimer;

  // ─── Init ──────────────────────────────────────────────────────────────────
  void initialize(String token) {
    authToken = token;
  }

  void setScreenSize(double width, double height) {
    _screenWidth = width;
    _screenHeight = height;
  }

  // ─── Location Tracking ─────────────────────────────────────────────────────
  Future<void> startLocationTracking() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      error = 'Location services disabled';
      notifyListeners();
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        error = 'Location permission denied';
        notifyListeners();
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      error = 'Location permission permanently denied';
      notifyListeners();
      return;
    }

    // Initial position
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _updatePosition(pos);
    } catch (e) {
      debugPrint('[AR] Initial position error: $e');
    }

    // Stream updates every 2 seconds
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 1, // meters
      ),
    ).listen(_updatePosition);
  }

  void _updatePosition(Position pos) {
    currentPosition = PhonePosition(
      lat: pos.latitude,
      lng: pos.longitude,
      accuracy: pos.accuracy,
      timestamp: pos.timestamp,
    );
    notifyListeners();
  }

  // ─── Compass Tracking ──────────────────────────────────────────────────────
  void startCompassTracking() {
    _compassSub = FlutterCompass.events?.listen((event) {
      if (event.heading != null) {
        compassHeading = event.heading!;
        notifyListeners();
      }
    });
  }

  // ─── Plot Data Fetching ────────────────────────────────────────────────────
  Future<void> fetchNearbyPlots({double radius = 500}) async {
    if (currentPosition == null) {
      // Try loading from cache
      final cached = await ARCacheService.loadPlots();
      if (cached != null) {
        nearbyPlots = cached;
        isOfflineMode = true;
        notifyListeners();
      }
      return;
    }

    isLoading = nearbyPlots.isEmpty;
    error = null;
    notifyListeners();

    try {
      final uri = Uri.parse('$kBackendUrl/api/ar/nearby-plots').replace(
        queryParameters: {
          'lat': currentPosition!.lat.toString(),
          'lng': currentPosition!.lng.toString(),
          'radius': radius.toString(),
        },
      );

      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer ${authToken ?? ''}',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final plotsList = data['plots'] as List<dynamic>? ?? [];
        nearbyPlots = plotsList
            .map((p) => PlotData.fromJson(p as Map<String, dynamic>))
            .toList();
        isOfflineMode = false;
        lastFetchTime = DateTime.now();

        // Cache for offline use
        await ARCacheService.savePlots(response.body);
      } else {
        throw Exception('HTTP ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('[AR] Fetch error: $e');
      // Try offline cache first
      final cached = await ARCacheService.loadPlots();
      if (cached != null) {
        nearbyPlots = cached;
        isOfflineMode = true;
      } else {
        // Use built-in mock data based on current GPS position
        nearbyPlots = _generateMockPlots(
          currentPosition!.lat,
          currentPosition!.lng,
        );
        isOfflineMode = true;
        lastFetchTime = DateTime.now();
        debugPrint('[AR] Using built-in mock data at ${currentPosition!.lat}, ${currentPosition!.lng}');
      }
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Generates mock plot data offset ~100m from the user's real position
  /// so AR overlays are visible and interactive without any backend
  List<PlotData> _generateMockPlots(double lat, double lng) {
    // Offset ~100m north-east so you can see it when facing NE
    final double dLat = 0.0009; // ~100m north
    final double dLng = 0.0012; // ~100m east

    return [
      PlotData(
        landId: 'GOV-MH-RN-0023',
        name: 'Ratnagiri Coastal Plot 3',
        polygon: [
          [lat + dLat, lng + dLng],
          [lat + dLat + 0.0008, lng + dLng],
          [lat + dLat + 0.0008, lng + dLng + 0.0008],
          [lat + dLat, lng + dLng + 0.0008],
          [lat + dLat, lng + dLng],
        ],
        centroid: Centroid(lat: lat + dLat + 0.0004, lng: lng + dLng + 0.0004),
        areaHectares: 12.4,
        speciesTags: [
          SpeciesTag(
            lat: lat + dLat + 0.0002,
            lng: lng + dLng + 0.0002,
            species: 'Red Mangrove',
            plantedDate: '2025-01-14',
            survivalRate: 87,
            carbonContribution: 0.3,
          ),
          SpeciesTag(
            lat: lat + dLat + 0.0006,
            lng: lng + dLng + 0.0005,
            species: 'Black Mangrove',
            plantedDate: '2025-03-01',
            survivalRate: 72,
            carbonContribution: 0.25,
          ),
          SpeciesTag(
            lat: lat + dLat + 0.0003,
            lng: lng + dLng + 0.0007,
            species: 'White Mangrove',
            plantedDate: '2025-06-10',
            survivalRate: 65,
            carbonContribution: 0.2,
          ),
        ],
        ndvi: const NdviData(
          value: 0.65,
          status: 'Healthy',
          recordedAt: '2026-03-01',
          changePercent: 44,
        ),
        credits: const CreditsData(
          total: 1240,
          verified: true,
          blockchainHash: '0x1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b',
        ),
        plantationZones: [
          PlantationZone(
            polygon: [
              [lat + dLat, lng + dLng],
              [lat + dLat + 0.0004, lng + dLng],
              [lat + dLat + 0.0004, lng + dLng + 0.0008],
              [lat + dLat, lng + dLng + 0.0008],
            ],
            status: 'planted',
            species: 'Red Mangrove',
          ),
          PlantationZone(
            polygon: [
              [lat + dLat + 0.0004, lng + dLng],
              [lat + dLat + 0.0008, lng + dLng],
              [lat + dLat + 0.0008, lng + dLng + 0.0008],
              [lat + dLat + 0.0004, lng + dLng + 0.0008],
            ],
            status: 'unplanted',
          ),
        ],
      ),
    ];
  }

  /// Start periodic refresh every 60 seconds
  void startAutoRefresh() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      fetchNearbyPlots();
    });
  }

  // ─── AR Calculations ───────────────────────────────────────────────────────
  /// Get screen position for a GPS coordinate
  Offset? getScreenPosition(double lat, double lng) {
    if (currentPosition == null) return null;

    final bearing = bearingTo(
      currentPosition!.lat, currentPosition!.lng,
      lat, lng,
    );
    final relAngle = relativeAngle(bearing, compassHeading);
    final distance = haversineDistance(
      currentPosition!.lat, currentPosition!.lng,
      lat, lng,
    );

    return toScreenPosition(
      relAngle: relAngle,
      distance: distance,
      screenWidth: _screenWidth,
      screenHeight: _screenHeight,
    );
  }

  /// Get distance from current position to a GPS coordinate
  double? getDistance(double lat, double lng) {
    if (currentPosition == null) return null;
    return haversineDistance(
      currentPosition!.lat, currentPosition!.lng,
      lat, lng,
    );
  }

  // ─── Dispose ───────────────────────────────────────────────────────────────
  @override
  void dispose() {
    _positionSub?.cancel();
    _compassSub?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }
}
