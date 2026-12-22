import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'controller.dart';
import 'models.dart';
import 'modes.dart';
import 'theme.dart';

/// Full-screen editor for the Fortnite Mode circle: drag the map under the fixed centre pin.
class ZonePicker extends StatefulWidget {
  final GameController c;
  const ZonePicker(this.c, {super.key});
  @override
  State<ZonePicker> createState() => _ZonePickerState();
}

class _ZonePickerState extends State<ZonePicker> {
  static const _minR = 50.0, _maxR = 20000.0;

  final map = MapController();
  late LatLng center;
  late double radius, endPercent;

  @override
  void initState() {
    super.initState();
    final cfg = widget.c.state!.config, f = widget.c.fix;
    center = zoneCenter(cfg) ?? (f != null ? LatLng(f.lat, f.lng) : const LatLng(52.52, 13.405));
    radius = cfg.zoneRadius.toDouble();
    endPercent = cfg.zoneEndPercent.toDouble();
  }

  @override
  void dispose() {
    map.dispose();
    super.dispose();
  }

  void _setRadius(double t) {
    // logarithmic slider, snapped to round numbers
    final r = _minR * pow(_maxR / _minR, t);
    final step = r < 1000 ? 10 : r < 5000 ? 50 : 250;
    setState(() => radius = ((r / step).round() * step).toDouble().clamp(_minR, _maxR));
  }

  void _save() {
    widget.c.sendConfig({
      'zoneLat': center.latitude,
      'zoneLng': center.longitude,
      'zoneRadius': radius.round(),
      'zoneEndPercent': endPercent.round(),
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.c.fix;
    return Scaffold(
      appBar: AppBar(backgroundColor: cBg, surfaceTintColor: Colors.transparent, title: const Text('Place the circle')),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            LayoutBuilder(builder: (_, box) => FlutterMap(
              mapController: map,
              options: MapOptions(
                initialCenter: center,
                initialZoom: zoomForCircle(center, radius, min(box.maxWidth, box.maxHeight) - 48),
                maxZoom: 19,
                backgroundColor: cField,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onPositionChanged: (cam, _) {
                  if (cam.center != center) setState(() => center = cam.center);
                },
              ),
              children: [
                darkTileLayer(),
                ...zoneLayers(center, radius, radius * endPercent / 100),
                if (f != null)
                  CircleLayer(circles: [
                    CircleMarker(
                        point: LatLng(f.lat, f.lng), radius: 8, color: cMe, borderColor: Colors.white, borderStrokeWidth: 3),
                  ]),
              ],
            )),
            const IgnorePointer(
              child: Center(
                // the pin's tip, not its middle, marks the centre
                child: Padding(
                  padding: EdgeInsets.only(bottom: 40),
                  child: Icon(Icons.location_on, size: 44, color: Colors.white, shadows: [Shadow(blurRadius: 8)]),
                ),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: Column(children: [
                _round(Icons.my_location_rounded, 'Center on me',
                    f == null ? null : () => map.move(LatLng(f.lat, f.lng), map.camera.zoom)),
                const SizedBox(height: 8),
                _round(Icons.fit_screen_rounded, 'Show the whole circle', () => map.fitCamera(fitCircle(center, radius))),
              ]),
            ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _slider('Start radius', fmtDist(radius), (log(radius / _minR) / log(_maxR / _minR)).clamp(0.0, 1.0), 0, 1,
                      _setRadius),
                  _slider('Smallest size', '${endPercent.round()}% · ${fmtDist(radius * endPercent / 100)}', endPercent, 1, 100,
                      (v) => setState(() => endPercent = v.roundToDouble())),
                  const SizedBox(height: 8),
                  AppButton('Use this circle', _save, kind: BtnKind.primary),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _slider(String label, String value, double v, double lo, double hi, ValueChanged<double> onChanged) =>
      Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: const TextStyle(color: cMuted)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        Slider(
          value: v,
          min: lo,
          max: hi,
          activeColor: cZone,
          inactiveColor: cLine,
          semanticFormatterCallback: (_) => value,
          onChanged: onChanged,
        ),
      ]);

  Widget _round(IconData icon, String tip, VoidCallback? onTap) => IconButton.filled(
        tooltip: tip,
        onPressed: onTap,
        icon: Icon(icon),
        style: IconButton.styleFrom(
            backgroundColor: cBg.withOpacity(.92),
            foregroundColor: cText,
            disabledBackgroundColor: cBg.withOpacity(.7),
            fixedSize: const Size(46, 46),
            side: const BorderSide(color: cLine)),
      );
}
