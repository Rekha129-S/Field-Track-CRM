import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:ft_ui/ft_ui.dart' show FtAppIcon;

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
                      child: const FtAppIcon(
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
                      child: const FtAppIcon(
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

class VisitRoutePreview extends StatelessWidget {
  const VisitRoutePreview({
    super.key,
    required this.hasFromPlace,
    required this.hasCurrentLocation,
    required this.hasDestination,
    required this.showRoute,
  });

  final bool hasFromPlace;
  final bool hasCurrentLocation;
  final bool hasDestination;
  final bool showRoute;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, 148);
            return SizedBox(
              height: size.height,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _RoutePreviewPainter(
                        hasFromPlace: hasFromPlace,
                        showRoute: showRoute && hasDestination,
                      ),
                    ),
                  ),
                  if (hasFromPlace)
                    Positioned(
                      left: size.width * .11,
                      top: size.height * .18,
                      child: const _RoutePreviewPin(
                        color: Color(0xFF18A957),
                      ),
                    ),
                  if (hasCurrentLocation)
                    Positioned(
                      left: size.width * .32,
                      top: size.height * .49,
                      child: Container(
                        width: 31,
                        height: 31,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF1768D5),
                            width: 3,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x3315233A),
                              blurRadius: 4,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const FtAppIcon(
                          Icons.my_location_rounded,
                          color: Color(0xFF1768D5),
                          size: 19,
                        ),
                      ),
                    ),
                  if (hasDestination)
                    Positioned(
                      left: size.width * .67,
                      top: size.height * .02,
                      child: const _RoutePreviewPin(
                        color: Color(0xFFE93643),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      );
}

class _RoutePreviewPin extends StatelessWidget {
  const _RoutePreviewPin({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => FtAppIcon(
        Icons.location_on_rounded,
        color: color,
        size: 36,
        shadows: const [
          Shadow(color: Color(0x330D1B2A), blurRadius: 3, offset: Offset(0, 2)),
        ],
      );
}

class _RoutePreviewPainter extends CustomPainter {
  const _RoutePreviewPainter({
    required this.hasFromPlace,
    required this.showRoute,
  });

  final bool hasFromPlace;
  final bool showRoute;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF0F2F4),
    );

    final parkPaint = Paint()..color = const Color(0xFFDDF3E4);
    final parks = [
      ui.Path()
        ..moveTo(0, 0)
        ..lineTo(size.width * .17, 0)
        ..lineTo(size.width * .22, size.height * .35)
        ..lineTo(size.width * .08, size.height * .5)
        ..lineTo(0, size.height * .43)
        ..close(),
      ui.Path()
        ..moveTo(size.width * .74, size.height * .61)
        ..lineTo(size.width, size.height * .48)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width * .82, size.height)
        ..close(),
    ];
    for (final park in parks) {
      canvas.drawPath(park, parkPaint);
    }

    final roadEdge = Paint()
      ..color = const Color(0xFFDDE2E7)
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final roads = [
      [Offset(-10, size.height * .72), Offset(size.width * .24, -10)],
      [Offset(size.width * .18, size.height + 8), Offset(size.width * .44, -8)],
      [Offset(size.width * .51, size.height + 8), Offset(size.width * .76, -8)],
      [Offset(size.width * .83, size.height + 8), Offset(size.width + 8, 0)],
      [
        Offset(-8, size.height * .18),
        Offset(size.width + 8, size.height * .77)
      ],
      [Offset(-8, size.height * .82), Offset(size.width + 8, size.height * .2)],
    ];
    for (final roadPoints in roads) {
      canvas
        ..drawLine(roadPoints[0], roadPoints[1], roadEdge)
        ..drawLine(roadPoints[0], roadPoints[1], road);
    }

    if (showRoute) {
      final path = ui.Path()
        ..moveTo(
          size.width * (hasFromPlace ? .15 : .34),
          size.height * (hasFromPlace ? .43 : .62),
        )
        ..lineTo(size.width * .35, size.height * .62)
        ..lineTo(size.width * .57, size.height * .62)
        ..lineTo(size.width * .72, size.height * .31);
      canvas
        ..drawPath(
          path,
          Paint()
            ..color = Colors.white
            ..strokeWidth = 10
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        )
        ..drawPath(
          path,
          Paint()
            ..color = const Color(0xFF1768D5)
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _RoutePreviewPainter oldDelegate) =>
      hasFromPlace != oldDelegate.hasFromPlace ||
      showRoute != oldDelegate.showRoute;
}
