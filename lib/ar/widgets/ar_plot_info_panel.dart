// lib/ar/widgets/ar_plot_info_panel.dart
// Top info panel showing plot details (always visible)

import 'package:flutter/material.dart';
import '../models/ar_models.dart';
import '../utils/ar_math.dart';

class ARPlotInfoPanel extends StatelessWidget {
  final PlotData plot;
  final double? distanceMeters;

  const ARPlotInfoPanel({
    super.key,
    required this.plot,
    this.distanceMeters,
  });

  @override
  Widget build(BuildContext context) {
    final ndviColor = _ndviColor(plot.ndvi.value);
    final distText = distanceMeters != null
        ? distanceMeters! < 1000
            ? '${distanceMeters!.toStringAsFixed(0)}m away'
            : '${(distanceMeters! / 1000).toStringAsFixed(1)}km away'
        : '—';

    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      left: 12,
      right: 12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xCC000000),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF00FF87).withOpacity(0.4),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plot.landId,
                        style: const TextStyle(
                          color: Color(0xFF00FF87),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        plot.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                _ndviBadge(plot.ndvi.value, ndviColor),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _infoChip(Icons.credit_card, '${plot.credits.total} CC',
                    const Color(0xFF00D4FF)),
                const SizedBox(width: 8),
                if (plot.credits.verified)
                  _infoChip(Icons.verified, 'Verified',
                      const Color(0xFF00FF87)),
                const Spacer(),
                _infoChip(Icons.near_me, distText, Colors.white70),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Last scan: ${plot.ndvi.recordedAt.isNotEmpty ? plot.ndvi.recordedAt : "—"} • ${plot.areaHectares.toStringAsFixed(1)} ha',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _ndviColor(double ndvi) {
    if (ndvi >= 0.6) return const Color(0xFF00FF87);
    if (ndvi >= 0.3) return const Color(0xFFFFD700);
    return const Color(0xFFFF3B3B);
  }

  Widget _ndviBadge(double ndvi, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color, width: 1),
      ),
      child: Column(
        children: [
          Text(
            ndvi.toStringAsFixed(2),
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            ndviStatusLabel(ndvi),
            style: TextStyle(color: color, fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 12),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
