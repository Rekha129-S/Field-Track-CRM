import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class VisitRouteMap extends StatelessWidget {
  const VisitRouteMap({
    super.key,
    required this.center,
    this.from,
    this.to,
    this.routePoints,
    this.selectingDestination = false,
    this.showDirectLineWhenRouteMissing = true,
    this.onDestinationSelected,
  });

  final LatLng center;
  final LatLng? from;
  final LatLng? to;
  final List<LatLng>? routePoints;
  final bool selectingDestination;
  final bool showDirectLineWhenRouteMissing;
  final ValueChanged<LatLng>? onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final actualRoute =
        routePoints != null && routePoints!.length >= 2 ? routePoints : null;
    final directLine = actualRoute == null &&
            showDirectLineWhenRouteMissing &&
            from != null &&
            to != null
        ? [from!, to!]
        : null;
    final boundsPoints = actualRoute ??
        (from != null && to != null && from != to ? [from!, to!] : null);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          FlutterMap(
            key: ValueKey(routePoints?.hashCode),
            options: MapOptions(
              initialCenter: center,
              initialZoom: 14,
              initialCameraFit: boundsPoints != null
                  ? CameraFit.bounds(
                      bounds: LatLngBounds.fromPoints(boundsPoints),
                      padding: const EdgeInsets.all(40),
                    )
                  : null,
              onTap: selectingDestination
                  ? (_, point) => onDestinationSelected?.call(point)
                  : null,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'app.fieldtrack.employee',
              ),
              if (actualRoute != null || directLine != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: actualRoute ?? directLine!,
                      strokeWidth: 4,
                      color: const Color(0xFF2563EB),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  if (from != null)
                    Marker(
                      point: from!,
                      width: 42,
                      height: 42,
                      child: const Icon(
                        Icons.my_location_rounded,
                        color: Color(0xFF2563EB),
                        size: 32,
                      ),
                    ),
                  if (to != null)
                    Marker(
                      point: to!,
                      width: 42,
                      height: 42,
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFDC2626),
                        size: 38,
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .9),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Text(
                  '© OpenStreetMap contributors',
                  style: TextStyle(fontSize: 10, color: Colors.black87),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
