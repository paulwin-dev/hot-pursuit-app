import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'controller.dart';
import 'models.dart';
import 'modes.dart';
import 'theme.dart';

class GameScreen extends StatefulWidget {
  final GameController c;
  const GameScreen(this.c, {super.key});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final map = MapController();
  bool ready = false, centered = false, fitted = false, armed = false;
  Timer? tick, armTimer;

  GameController get c => widget.c;

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(milliseconds: 500), (_) => mounted ? setState(() {}) : null);
    c.addListener(_onChange);
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    tick?.cancel();
    armTimer?.cancel();
    super.dispose();
  }

  void _onChange() {
    if (!ready) return;
    if (!centered && c.fix != null) {
      centered = true;
      map.move(LatLng(c.fix!.lat, c.fix!.lng), 17);
    }
    if (!fitted && c.canSee && c.locations.isNotEmpty) {
      fitted = true;
      _fit();
    }
  }

  void _fit() {
    final pts = [for (final l in c.locations.values) LatLng(l.lat, l.lng)];
    if (c.fix != null) pts.add(LatLng(c.fix!.lat, c.fix!.lng));
    final z = c.state!.zone;
    pts.addAll([
      for (final l in [...c.live.runners.values, ...c.live.hunters.values]) LatLng(l.lat, l.lng),
      for (final u in c.state!.powerups) LatLng(u.lat, u.lng),
      if (z != null) ...circlePoints(LatLng(z.lat, z.lng), z.radiusAt(c.now), 4),
    ]);
    if (pts.isEmpty) return;
    map.fitCamera(CameraFit.coordinates(
        coordinates: pts, padding: const EdgeInsets.fromLTRB(70, 180, 70, 180), maxZoom: 18));
  }

  void _caughtTap() {
    if (!armed) {
      setState(() => armed = true);
      armTimer = Timer(const Duration(seconds: 4), () => mounted ? setState(() => armed = false) : null);
      return;
    }
    armTimer?.cancel();
    setState(() => armed = false);
    c.caught();
  }

  Future<void> _confirmEnd() async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              backgroundColor: cPanel,
              title: const Text('End the game for everyone?'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('End game')),
              ],
            ));
    if (ok == true) c.endGame();
  }

  @override
  Widget build(BuildContext context) {
    final st = c.state!, m = c.me!;
    final top = MediaQuery.of(context).padding.top;
    final bottom = MediaQuery.of(context).padding.bottom;
    final playing = st.phase == 'playing';
    final now = c.now;
    final runners = st.players.where((p) => p.role == 'runner').toList();
    final free = runners.where((p) => p.status == 'active').length;
    final label = m.status == 'caught' ? 'out' : (m.role ?? '');
    final g = c.gps;

    final active = m.role == 'runner' && m.status == 'active';

    String lastReveal = 'No reveal yet';
    if (c.lastRevealAt != null) {
      final mins = (now - c.lastRevealAt!) ~/ 60000;
      lastReveal = mins < 1 ? 'Revealed just now' : 'Revealed $mins min ago';
      if (c.canSee && c.hiddenRunners > 0) lastReveal += ' · ${c.hiddenRunners} hidden by Ghost';
    }

    return Scaffold(
      body: Stack(children: [
        Positioned.fill(child: _map(m)),
        // HUD
        Positioned(
          top: top + 8, left: 8, right: 8,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: _box(.92),
            child: Column(children: [
            Row(children: [
              Pill(label.isEmpty ? '' : label[0].toUpperCase() + label.substring(1),
                  bg: m.role == 'hunter' ? cHunter : cRunner,
                  border: m.role == 'hunter' ? cHunter : cRunner,
                  fg: m.role == 'hunter' ? const Color(0xFF1A0903) : const Color(0xFF04211D)),
              const Spacer(),
              _clock('Time left', playing ? fmtMs(st.endsAt - now) : '--:--'),
              const SizedBox(width: 12),
              _clock('Next reveal', playing ? (st.revealing ? 'now' : fmtMs(st.nextRevealAt - now)) : '--:--'),
            ]),
            if (playing && st.zone != null) _zoneStrip(st.zone!, now, active),
            ]),
          ),
          if (playing && active && c.live.outside)
            _banner(Icons.warning_amber_rounded, 'Outside the circle. Hunters see you live.', null),
          if (playing)
            for (final l in c.live.runners.values)
              _banner(Icons.my_location_rounded, '${l.name} is outside the circle',
                  () => map.move(LatLng(l.lat, l.lng), 17)),
          const SizedBox(height: 12),
          // map buttons
          Align(alignment: Alignment.centerRight, child: Column(children: [
            _round('Fit', _fit),
            const SizedBox(height: 8),
            _round('Me', () => c.fix == null ? null : map.move(LatLng(c.fix!.lat, c.fix!.lng), map.camera.zoom < 17 ? 17 : map.camera.zoom)),
          ])),
          ]),
        ),
        // dock
        Positioned(
          left: 8, right: 8, bottom: bottom + 8,
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .42),
            padding: const EdgeInsets.all(12),
            decoration: _box(.95),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '$free of ${runners.length} runners free ', style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: lastReveal, style: const TextStyle(color: cMuted)),
                    ])),
                  ),
                  Pill(g.text,
                      fg: g.kind == 'ok' ? cRunner : g.kind == 'bad' ? cHunter : cMuted,
                      border: g.kind == 'ok' ? cRunner : g.kind == 'bad' ? cHunter : cLine),
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final p in runners)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          color: (p.status == 'caught' ? cCaught : cRunner).withOpacity(.15)),
                      child: Text(p.name,
                          style: TextStyle(
                              fontSize: 13,
                              color: p.status == 'caught' ? cCaught : cRunner,
                              decoration: p.status == 'caught' ? TextDecoration.lineThrough : null)),
                    ),
                ]),
                if (playing && active) ..._effects(now),
                if (playing && active) ...[
                  const SizedBox(height: 10),
                  AppButton(armed ? 'Tap again to confirm' : 'I was caught', _caughtTap, kind: BtnKind.danger),
                ],
                if (playing) for (final u in st.powerups) _powerupRow(u, active),
                if (c.isHost && playing) ...[
                  const SizedBox(height: 10),
                  AppButton('End game', _confirmEnd, kind: BtnKind.ghost, small: true),
                ],
              ]),
            ),
          ),
        ),
        if (st.phase == 'ended') _endOverlay(st, m),
      ]),
    );
  }

  Widget _zoneStrip(Zone z, int now, bool active) {
    final r = z.radiusAt(now), f = c.fix;
    var text = '', col = cMuted;
    if (active && f != null) {
      final d = r - metersBetween(LatLng(f.lat, f.lng), LatLng(z.lat, z.lng));
      text = d >= 0 ? '${fmtDist(d)} to the edge' : '${fmtDist(-d)} outside';
      col = d < 0 ? cHunter : d < 40 ? cPowerup : cRunner;
    }
    final shrinking = now < z.smallestAt;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            minHeight: 4,
            value: ((now - z.startsAt) / (z.smallestAt - z.startsAt)).clamp(0.0, 1.0),
            color: cZone,
            backgroundColor: cLine,
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          const Icon(Icons.blur_circular_rounded, size: 16, color: cZone),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                shrinking
                    ? 'Circle ${fmtDist(r)}, smallest in ${fmtMs(z.smallestAt - now)}'
                    : 'Circle ${fmtDist(r)}, at its smallest',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontFeatures: [FontFeature.tabularFigures()])),
          ),
          if (text.isNotEmpty)
            Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: col)),
        ]),
      ]),
    );
  }

  Widget _banner(IconData icon, String text, VoidCallback? onTap) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Material(
          color: cHunter,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(children: [
                Icon(icon, size: 20, color: const Color(0xFF1A0903)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(text,
                        style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1A0903)))),
                if (onTap != null)
                  const Text('Show', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1A0903))),
              ]),
            ),
          ),
        ),
      );

  /// This runner's active powerups.
  List<Widget> _effects(int now) {
    final l = c.live;
    final items = <(String, String)>[
      if (l.ghosts > 0) ('ghost', l.ghosts > 1 ? 'Hidden from next ${l.ghosts} reveals' : 'Hidden from next reveal'),
      if (l.shieldUntil > now) ('shield', 'Shield ${fmtMs(l.shieldUntil - now)}'),
      if (l.pingUntil > now) ('ping', 'Hunters visible ${fmtMs(l.pingUntil - now)}'),
    ];
    if (items.isEmpty) return const [];
    return [
      const SizedBox(height: 10),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (kind, text) in items)
          Container(
            padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
            decoration: BoxDecoration(
              color: powerupInfo(kind).color.withOpacity(.15),
              border: Border.all(color: powerupInfo(kind).color),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(powerupInfo(kind).icon, size: 16, color: powerupInfo(kind).color),
              const SizedBox(width: 6),
              Text(text,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: powerupInfo(kind).color,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
      ]),
    ];
  }

  Widget _powerupRow(Powerup u, bool active) {
    final info = powerupInfo(u.kind), f = c.fix;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => map.move(LatLng(u.lat, u.lng), 17),
        child: Row(children: [
          PowerupBadge(u.kind, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(info.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(active ? info.description : 'Runners can pick this up.',
                  style: const TextStyle(color: cMuted, fontSize: 13)),
            ]),
          ),
          if (f != null) ...[
            const SizedBox(width: 8),
            Text(fmtDist(metersBetween(LatLng(f.lat, f.lng), LatLng(u.lat, u.lng))),
                style: TextStyle(fontWeight: FontWeight.w700, color: info.color)),
          ],
        ]),
      ),
    );
  }

  Widget _nameTag(String text, {Color border = cLine}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: cBg.withOpacity(.92), border: Border.all(color: border), borderRadius: BorderRadius.circular(6)),
        child: Text(text,
            overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
      );

  /// Pulsing dot with a name tag, for positions that update live.
  List<Marker> _liveMarkers(String id, RevealedLoc l, Color color) {
    final ll = LatLng(l.lat, l.lng);
    return [
      Marker(
        key: ValueKey('live$id'),
        point: ll, width: 64, height: 64,
        child: Pulse(
          color: color, size: 64,
          child: Container(
            width: 20, height: 20,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: color, border: Border.all(color: Colors.white, width: 3)),
          ),
        ),
      ),
      Marker(
        key: ValueKey('tag$id'),
        point: ll, width: 180, height: 44, alignment: Alignment.topCenter,
        child: Align(
            alignment: Alignment.topCenter,
            child: _nameTag('${l.name} · ${l.stale ? 'signal lost' : 'live'}', border: color)),
      ),
    ];
  }

  Widget _map(Player m) {
    final st = c.state!;
    final accCircles = <CircleMarker>[], dots = <CircleMarker>[];
    final labels = <Marker>[];
    if (c.canSee) {
      c.locations.forEach((id, l) {
        if (c.live.runners.containsKey(id)) return; // shown live instead
        final p = c.state!.players.where((x) => x.id == id).firstOrNull;
        final col = p?.status == 'caught' ? cCaught : cRunner;
        final ll = LatLng(l.lat, l.lng);
        if (l.accuracy != null && l.accuracy! > 0) {
          accCircles.add(CircleMarker(
              point: ll, radius: l.accuracy!, useRadiusInMeter: true,
              color: col.withOpacity(.12), borderColor: col, borderStrokeWidth: 1));
        }
        dots.add(CircleMarker(point: ll, radius: 9, color: col, borderColor: Colors.white, borderStrokeWidth: 3));
        labels.add(Marker(
          point: ll, width: 160, height: 44, alignment: Alignment.topCenter,
          child: Align(
            alignment: Alignment.topCenter,
            child: _nameTag(l.name + (l.stale ? ' (old fix)' : '')),
          ),
        ));
      });
    }
    final f = c.fix;
    return FlutterMap(
      mapController: map,
      options: MapOptions(
        initialCenter: const LatLng(52.52, 13.405),
        initialZoom: 13,
        maxZoom: 19,
        backgroundColor: cField,
        onMapReady: () {
          ready = true;
          _onChange();
        },
      ),
      children: [
        darkTileLayer(),
        if (st.zone != null)
          ...zoneLayers(LatLng(st.zone!.lat, st.zone!.lng), st.zone!.radiusAt(c.now), st.zone!.endRadius),
        CircleLayer(circles: [...accCircles, ...dots]),
        MarkerLayer(markers: [
          for (final u in st.powerups)
            Marker(
              key: ValueKey('power${u.id}'),
              point: LatLng(u.lat, u.lng), width: 84, height: 84,
              child: Pulse(color: powerupInfo(u.kind).color, size: 84, child: PowerupBadge(u.kind, size: 38)),
            ),
          ...labels,
          for (final e in c.live.runners.entries) ..._liveMarkers(e.key, e.value, cRunner),
          for (final e in c.live.hunters.entries) ..._liveMarkers(e.key, e.value, cHunter),
        ]),
        if (f != null)
          CircleLayer(circles: [
            CircleMarker(
                point: LatLng(f.lat, f.lng), radius: f.accuracy, useRadiusInMeter: true,
                color: cMe.withOpacity(.1), borderColor: cMe, borderStrokeWidth: 1),
            CircleMarker(
                point: LatLng(f.lat, f.lng), radius: 8, color: cMe,
                borderColor: Colors.white, borderStrokeWidth: 3),
          ]),
      ],
    );
  }

  BoxDecoration _box(double o) => BoxDecoration(
      color: cBg.withOpacity(o), border: Border.all(color: cLine), borderRadius: BorderRadius.circular(14));

  Widget _clock(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: cMuted)),
        Text(value,
            style: const TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800, height: 1.1, fontFeatures: [FontFeature.tabularFigures()])),
      ]);

  Widget _round(String label, VoidCallback onTap) => Material(
        color: cBg.withOpacity(.92),
        shape: const CircleBorder(side: BorderSide(color: cLine)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 46, height: 46, child: Center(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)))),
        ),
      );

  Widget _endOverlay(GameState st, Player m) {
    final w = st.winner;
    final won = w != null && ((w == 'hunters') == (m.role == 'hunter'));
    var title = w == 'hunters' ? 'Hunters win' : w == 'runners' ? 'Runners win' : 'Game ended';
    if (won) title += ' · you won';
    final text = w == 'hunters'
        ? 'Every runner was caught.'
        : w == 'runners'
            ? 'Time ran out with runners still free.'
            : 'The host ended the game.';
    return Positioned.fill(
      child: Container(
        color: const Color(0xCC050910),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Panel(children: [
              Center(child: Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
              Center(child: Text(text, style: const TextStyle(color: cMuted))),
              AppButton('Back to home', c.leaveLocal, kind: BtnKind.primary),
            ]),
          ),
        ),
      ),
    );
  }
}