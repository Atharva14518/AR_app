// lib/ar/services/ar_cache_service.dart
// CarbonTrace AR — Offline Cache Service

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ar_models.dart';

class ARCacheService {
  static const String _plotsKey = 'ar_cached_plots';
  static const String _plotsTimestampKey = 'ar_cached_plots_timestamp';

  /// Save raw JSON string of plots response
  static Future<void> savePlots(String rawJson) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_plotsKey, rawJson);
      await prefs.setString(
        _plotsTimestampKey,
        DateTime.now().toIso8601String(),
      );
    } catch (e) {
      debugPrint('[CACHE] Save error: $e');
    }
  }

  /// Load cached plots — returns null if no cache
  static Future<List<PlotData>?> loadPlots() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_plotsKey);
      if (raw == null) return null;

      final data = jsonDecode(raw) as Map<String, dynamic>;
      final plotsList = data['plots'] as List<dynamic>? ?? [];
      return plotsList
          .map((p) => PlotData.fromJson(p as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[CACHE] Load error: $e');
      return null;
    }
  }

  /// Get timestamp of last cached data
  static Future<DateTime?> getCacheTimestamp() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ts = prefs.getString(_plotsTimestampKey);
      if (ts == null) return null;
      return DateTime.parse(ts);
    } catch (_) {
      return null;
    }
  }

  /// Queue a verification note for offline sync
  static Future<void> queueVerificationNote(Map<String, dynamic> note) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getStringList('ar_pending_verifications') ?? [];
      existing.add(jsonEncode(note));
      await prefs.setStringList('ar_pending_verifications', existing);
    } catch (e) {
      debugPrint('[CACHE] Queue error: $e');
    }
  }

  /// Get all pending verification notes
  static Future<List<Map<String, dynamic>>> getPendingVerifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getStringList('ar_pending_verifications') ?? [];
      return pending
          .map((s) => jsonDecode(s) as Map<String, dynamic>)
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Clear synced verification notes
  static Future<void> clearPendingVerifications() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ar_pending_verifications');
  }
}
