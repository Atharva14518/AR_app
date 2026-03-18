// lib/ar/models/ar_models.dart
// CarbonTrace AR Data Models

/// Species tag — individual tree/plant location
class SpeciesTag {
  final double lat;
  final double lng;
  final String species;
  final String plantedDate;
  final double survivalRate;
  final double carbonContribution;

  const SpeciesTag({
    required this.lat,
    required this.lng,
    required this.species,
    required this.plantedDate,
    required this.survivalRate,
    required this.carbonContribution,
  });

  factory SpeciesTag.fromJson(Map<String, dynamic> json) => SpeciesTag(
    lat: (json['lat'] as num).toDouble(),
    lng: (json['lng'] as num).toDouble(),
    species: json['species'] as String? ?? 'Unknown',
    plantedDate: json['planted_date'] as String? ?? '',
    survivalRate: (json['survival_rate'] as num?)?.toDouble() ?? 0,
    carbonContribution: (json['carbon_contribution'] as num?)?.toDouble() ?? 0,
  );
}

/// NDVI data for a plot
class NdviData {
  final double value;
  final String status;
  final String recordedAt;
  final double changePercent;

  const NdviData({
    required this.value,
    required this.status,
    required this.recordedAt,
    required this.changePercent,
  });

  factory NdviData.fromJson(Map<String, dynamic> json) => NdviData(
    value: (json['value'] as num?)?.toDouble() ?? 0,
    status: json['status'] as String? ?? 'Unknown',
    recordedAt: json['recorded_at'] as String? ?? '',
    changePercent: (json['change_percent'] as num?)?.toDouble() ?? 0,
  );
}

/// Carbon credits data
class CreditsData {
  final int total;
  final bool verified;
  final String blockchainHash;

  const CreditsData({
    required this.total,
    required this.verified,
    required this.blockchainHash,
  });

  factory CreditsData.fromJson(Map<String, dynamic> json) => CreditsData(
    total: (json['total'] as num?)?.toInt() ?? 0,
    verified: json['verified'] as bool? ?? false,
    blockchainHash: json['blockchain_hash'] as String? ?? '',
  );
}

/// Plantation zone within a plot
class PlantationZone {
  final List<List<double>> polygon;
  final String status; // 'planted' | 'unplanted'
  final String? species;

  const PlantationZone({
    required this.polygon,
    required this.status,
    this.species,
  });

  factory PlantationZone.fromJson(Map<String, dynamic> json) {
    final rawPolygon = json['polygon'] as List<dynamic>? ?? [];
    return PlantationZone(
      polygon: rawPolygon.map((p) {
        final coords = p as List<dynamic>;
        return [
          (coords[0] as num).toDouble(),
          (coords[1] as num).toDouble(),
        ];
      }).toList(),
      status: json['status'] as String? ?? 'unplanted',
      species: json['species'] as String?,
    );
  }

  bool get isPlanted => status == 'planted';
}

/// Centroid position
class Centroid {
  final double lat;
  final double lng;

  const Centroid({required this.lat, required this.lng});

  factory Centroid.fromJson(Map<String, dynamic> json) => Centroid(
    lat: (json['lat'] as num).toDouble(),
    lng: (json['lng'] as num).toDouble(),
  );
}

/// Main plot data returned from /api/ar/nearby-plots
class PlotData {
  final String landId;
  final String name;
  final List<List<double>> polygon;
  final Centroid centroid;
  final double areaHectares;
  final List<SpeciesTag> speciesTags;
  final NdviData ndvi;
  final CreditsData credits;
  final List<PlantationZone> plantationZones;

  const PlotData({
    required this.landId,
    required this.name,
    required this.polygon,
    required this.centroid,
    required this.areaHectares,
    required this.speciesTags,
    required this.ndvi,
    required this.credits,
    required this.plantationZones,
  });

  factory PlotData.fromJson(Map<String, dynamic> json) {
    final rawPolygon = json['polygon'] as List<dynamic>? ?? [];
    return PlotData(
      landId: json['land_id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unnamed Plot',
      polygon: rawPolygon.map((p) {
        final coords = p as List<dynamic>;
        return [
          (coords[0] as num).toDouble(),
          (coords[1] as num).toDouble(),
        ];
      }).toList(),
      centroid: json['centroid'] != null
          ? Centroid.fromJson(json['centroid'] as Map<String, dynamic>)
          : const Centroid(lat: 0, lng: 0),
      areaHectares: (json['area_hectares'] as num?)?.toDouble() ?? 0,
      speciesTags: (json['species_tags'] as List<dynamic>?)
          ?.map((t) => SpeciesTag.fromJson(t as Map<String, dynamic>))
          .toList() ?? [],
      ndvi: json['ndvi'] != null
          ? NdviData.fromJson(json['ndvi'] as Map<String, dynamic>)
          : const NdviData(value: 0, status: 'Unknown', recordedAt: '', changePercent: 0),
      credits: json['credits'] != null
          ? CreditsData.fromJson(json['credits'] as Map<String, dynamic>)
          : const CreditsData(total: 0, verified: false, blockchainHash: ''),
      plantationZones: (json['plantation_zones'] as List<dynamic>?)
          ?.map((z) => PlantationZone.fromJson(z as Map<String, dynamic>))
          .toList() ?? [],
    );
  }
}

/// NDVI timeline data point
class NdviTimelinePoint {
  final String date;
  final double ndvi;

  const NdviTimelinePoint({required this.date, required this.ndvi});

  factory NdviTimelinePoint.fromJson(Map<String, dynamic> json) =>
      NdviTimelinePoint(
        date: json['date'] as String? ?? '',
        ndvi: (json['ndvi'] as num?)?.toDouble() ?? 0,
      );
}

/// GPS position
class PhonePosition {
  final double lat;
  final double lng;
  final double accuracy;
  final DateTime timestamp;

  const PhonePosition({
    required this.lat,
    required this.lng,
    required this.accuracy,
    required this.timestamp,
  });
}
