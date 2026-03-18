// lib/ar/widgets/ar_species_tags_layer.dart
// Floating species tag labels overlaid on camera feed

import 'package:flutter/material.dart';
import '../models/ar_models.dart';
import '../utils/ar_math.dart';

class ARSpeciesTagsLayer extends StatelessWidget {
  final List<SpeciesTag> tags;
  final double myLat;
  final double myLng;
  final double compassHeading;
  final double screenWidth;
  final double screenHeight;
  final Function(SpeciesTag)? onTagTap;

  const ARSpeciesTagsLayer({
    super.key,
    required this.tags,
    required this.myLat,
    required this.myLng,
    required this.compassHeading,
    required this.screenWidth,
    required this.screenHeight,
    this.onTagTap,
  });

  String _speciesEmoji(String species) {
    final s = species.toLowerCase();
    if (s.contains('red')) return '🌿';
    if (s.contains('black')) return '🌱';
    if (s.contains('white')) return '🍃';
    if (s.contains('seagrass')) return '🌊';
    return '🌿';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: tags.map((tag) => _buildTag(tag)).toList(),
    );
  }

  Widget _buildTag(SpeciesTag tag) {
    final bearing = bearingTo(myLat, myLng, tag.lat, tag.lng);
    final relAngle = relativeAngle(bearing, compassHeading);
    final distance = haversineDistance(myLat, myLng, tag.lat, tag.lng);

    final pos = toScreenPosition(
      relAngle: relAngle,
      distance: distance,
      screenWidth: screenWidth,
      screenHeight: screenHeight,
    );

    if (pos == null) return const SizedBox.shrink();

    final opacity = lerpOpacity(distance);
    final scale = distanceScale(distance);
    final showFull = distance < 200; // Full detail only when close

    return Positioned(
      left: pos.dx - (showFull ? 75 : 30),
      top: pos.dy - (showFull ? 80 : 25),
      child: GestureDetector(
        onTap: () => onTagTap?.call(tag),
        child: Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: scale,
            child: showFull
                ? _fullTagCard(tag)
                : _minimalTagDot(tag),
          ),
        ),
      ),
    );
  }

  Widget _fullTagCard(SpeciesTag tag) {
    final survivalColor = tag.survivalRate >= 80
        ? const Color(0xFF00FF87)
        : tag.survivalRate >= 60
            ? const Color(0xFFFFD700)
            : const Color(0xFFFF3B3B);

    return Container(
      width: 150,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xE0000000),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF00D4FF).withOpacity(0.6),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00D4FF).withOpacity(0.15),
            blurRadius: 12,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(_speciesEmoji(tag.species), style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  tag.species,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Planted: ${tag.plantedDate}',
            style: const TextStyle(color: Colors.white54, fontSize: 10),
          ),
          const SizedBox(height: 6),
          // Survival rate bar
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: tag.survivalRate / 100,
                    backgroundColor: Colors.white12,
                    valueColor: AlwaysStoppedAnimation<Color>(survivalColor),
                    minHeight: 4,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${tag.survivalRate.toStringAsFixed(0)}%',
                style: TextStyle(
                  color: survivalColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${tag.carbonContribution.toStringAsFixed(2)} t CO₂',
            style: const TextStyle(
              color: Color(0xFF00D4FF),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _minimalTagDot(SpeciesTag tag) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xCC000000),
        border: Border.all(color: const Color(0xFF00D4FF), width: 1.5),
      ),
      child: Center(
        child: Text(
          _speciesEmoji(tag.species),
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }
}
