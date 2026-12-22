import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'models.dart';
import 'theme.dart';

// ---- powerups ----

class PowerupInfo {
  final String name, description;
  final IconData icon;
  final Color color;
  const PowerupInfo(this.name, this.description, this.icon, this.color);
}

const kPowerups = <String, PowerupInfo>{
  'delay': PowerupInfo('Extra Time', 'Pushes the next reveal back by 30 seconds.',
      Icons.more_time_rounded, Color(0xFFFFC94D)),
  'ghost': PowerupInfo('Ghost', 'Hides you from the next reveal.',
      Icons.visibility_off_rounded, Color(0xFFB9C7FF)),
  'ping': PowerupInfo('Hunter Ping', 'Shows every hunter to all runners for 20 seconds.',
      Icons.radar_rounded, Color(0xFFFF8A6B)),
  'shield': PowerupInfo('Zone Shield', 'Leave the circle for 60 seconds without being exposed.',
      Icons.shield_rounded, Color(0xFF6BE38F)),
};

PowerupInfo powerupInfo(String kind) =>
    kPowerups[kind] ??
    const PowerupInfo('Powerup', 'A mystery powerup.', Icons.bolt_rounded, cPowerup);

/// Round, softly glowing powerup icon.
class PowerupBadge extends StatelessWidget {
  final String kind;
  final double size;
  const PowerupBadge(this.kind, {super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final p = powerupInfo(kind);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color.alphaBlend(p.color.withOpacity(.2), cBg),
        border: Border.all(color: p.color, width: 2),
      ),
      child: Icon(p.icon, size: size * .56, color: p.color),
    );
  }
}

/// Expanding ring behind [child], for things on the map that need attention.
class Pulse extends StatefulWidget {
  final Color color;
  final double size;
  final Widget child;
  const Pulse({super.key, required this.color, required this.size, required this.child});
  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      ctrl
        ..stop()
        ..value = .4;
    } else if (!ctrl.isAnimating) {
      ctrl.repeat();
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: Stack(alignment: Alignment.center, children: [
          AnimatedBuilder(
            animation: ctrl,
            builder: (_, __) => Container(
              width: widget.size * (.35 + .65 * ctrl.value),
              height: widget.size * (.35 + .65 * ctrl.value),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withOpacity(.35 * (1 - ctrl.value)),
                border: Border.all(color: widget.color.withOpacity(1 - ctrl.value), width: 2),
              ),
            ),
          ),
          widget.child,
        ]),
      );
}

// ---- map ----

// invert + hue-rotate(180deg): turns standard OSM tiles into a dark theme
const _darkTiles = ColorFilter.matrix(<double>[
  0.574, -1.430, -0.144, 0, 255,
  -0.426, -0.430, -0.144, 0, 255,
  -0.426, -1.430, 0.856, 0, 255,
  0, 0, 0, 1, 0,
]);

Widget darkTileLayer() => ColorFiltered(
      colorFilter: _darkTiles,
      child: TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.example.manhunt', // change to your app id
        maxNativeZoom: 19,
      ),
    );

const _geo = Distance(roundResult: false);
double metersBetween(LatLng a, LatLng b) => _geo.as(LengthUnit.Meter, a, b);

List<LatLng> circlePoints(LatLng center, double radius, [int n = 120]) =>
    [for (var i = 0; i < n; i++) _geo.offset(center, radius, i * 360 / n - 180)];

CameraFit fitCircle(LatLng center, double radius, {EdgeInsets padding = const EdgeInsets.all(24)}) =>
    CameraFit.coordinates(coordinates: circlePoints(center, radius, 4), padding: padding);

/// Zoom at which the circle fills [pixels]. Used for the first camera position instead of
/// `initialCameraFit`, which leaves the tiles unpainted until the map is moved.
double zoomForCircle(LatLng center, double radius, double pixels) =>
    (log(156543.034 * cos(center.latitudeInRad) * pixels / (2 * radius)) / ln2).clamp(1.0, 19.0);

/// The safe circle: everything outside is tinted, the smallest circle is dashed.
List<Widget> zoneLayers(LatLng center, double radius, double endRadius) {
  final edge = circlePoints(center, radius);
  final end = circlePoints(center, endRadius);
  final top = min(85.0, center.latitude + 8), bottom = max(-85.0, center.latitude - 8);
  final left = center.longitude - 12, right = center.longitude + 12;
  return [
    PolygonLayer(simplificationTolerance: 0, polygonCulling: false, polygons: [
      Polygon(
        points: [LatLng(top, left), LatLng(top, right), LatLng(bottom, right), LatLng(bottom, left)],
        holePointsList: [edge],
        color: cZone.withOpacity(.26),
      ),
    ]),
    PolylineLayer(simplificationTolerance: 0, polylines: [
      if (endRadius < radius - 1)
        Polyline(
          points: [...end, end.first],
          strokeWidth: 2,
          color: Colors.white.withOpacity(.6),
          pattern: StrokePattern.dashed(segments: const [8, 8]),
        ),
      Polyline(points: [...edge, edge.first], strokeWidth: 9, color: cZone.withOpacity(.25)),
      Polyline(points: [...edge, edge.first], strokeWidth: 3, color: cZone),
    ]),
  ];
}

LatLng? zoneCenter(Config c) => c.zoneLat == null || c.zoneLng == null ? null : LatLng(c.zoneLat!, c.zoneLng!);
