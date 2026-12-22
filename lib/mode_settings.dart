import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import 'controller.dart';
import 'lobby_screen.dart';
import 'models.dart';
import 'modes.dart';
import 'theme.dart';
import 'zone_picker.dart';

/// Lobby panel with the optional game modes. Read-only for everyone but the host.
class ModeSettings extends StatelessWidget {
  final GameController c;
  const ModeSettings(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final cfg = c.state!.config, host = c.isHost;
    return Panel(children: [
      const Text('Game modes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      _ModeCard(
        icon: Icons.blur_circular_rounded,
        color: cZone,
        title: 'Fortnite Mode',
        description: 'Stay in the shrinking circle. Runners outside it are shown live to the hunters.',
        on: cfg.fortnite,
        onChanged: host ? c.setFortnite : null,
        children: _zone(context, cfg, host),
      ),
      _ModeCard(
        icon: Icons.bolt_rounded,
        color: cPowerup,
        title: 'Powerups',
        description: 'A rare powerup may appear on the map after each reveal. Runners walk to it to pick it up.',
        on: cfg.powerups,
        onChanged: host ? (v) => c.sendConfig({'powerups': v}) : null,
        children: _powerups(cfg, host),
      ),
    ]);
  }

  List<Widget> _zone(BuildContext context, Config cfg, bool host) {
    final center = zoneCenter(cfg);
    final shrinkMs = cfg.totalMinutes * 60000 * .9;
    void pick() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ZonePicker(c)));
    return [
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 180,
          child: Stack(children: [
            Positioned.fill(
              child: center == null
                  ? const ColoredBox(
                      color: cField,
                      child: Center(child: Text('No circle placed yet', style: TextStyle(color: cMuted))))
                  : IgnorePointer(
                      child: FlutterMap(
                        // a new key resets the camera when the circle changes
                        key: ValueKey('$center ${cfg.zoneRadius}'),
                        options: MapOptions(
                          initialCenter: center,
                          initialZoom: zoomForCircle(center, cfg.zoneRadius.toDouble(), 152),
                          backgroundColor: cField,
                        ),
                        children: [
                          darkTileLayer(),
                          ...zoneLayers(center, cfg.zoneRadius.toDouble(), cfg.zoneRadius * cfg.zoneEndPercent / 100),
                        ],
                      ),
                    ),
            ),
            if (host) Positioned.fill(child: Material(color: Colors.transparent, child: InkWell(onTap: pick))),
          ]),
        ),
      ),
      if (host)
        AppButton(center == null ? 'Place the circle' : 'Move the circle', pick, small: true)
      else if (center == null)
        const Text('The host still has to place the circle.', style: TextStyle(color: cMuted, fontSize: 13)),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: NumField('Start radius (m)', cfg.zoneRadius, host, (v) => c.sendConfig({'zoneRadius': v}))),
        const SizedBox(width: 12),
        Expanded(
            child: NumField('Smallest size (%)', cfg.zoneEndPercent, host, (v) => c.sendConfig({'zoneEndPercent': v}))),
      ]),
      Text(
          'Shrinks from ${fmtDist(cfg.zoneRadius)} to ${fmtDist(cfg.zoneRadius * cfg.zoneEndPercent / 100)} '
          'over ${fmtMs(shrinkMs)}, then stays there for the last ${fmtMs(cfg.totalMinutes * 60000 - shrinkMs)}.',
          style: const TextStyle(color: cMuted, fontSize: 13)),
    ];
  }

  List<Widget> _powerups(Config cfg, bool host) => [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: NumField('Chance per reveal (%)', cfg.powerupChance, host, (v) => c.sendConfig({'powerupChance': v}))),
          if (!cfg.fortnite) ...[
            const SizedBox(width: 12),
            Expanded(
                child: NumField('Spawn range (m)', cfg.powerupRange, host, (v) => c.sendConfig({'powerupRange': v}))),
          ],
        ]),
        Text(
            cfg.fortnite
                ? 'Powerups appear anywhere inside the circle at that moment.'
                : 'Powerups appear within ${fmtDist(cfg.powerupRange)} of the middle point between all runners.',
            style: const TextStyle(color: cMuted, fontSize: 13)),
        for (final e in kPowerups.entries)
          if (e.key != 'shield' || cfg.fortnite)
            Row(children: [
              PowerupBadge(e.key, size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.value.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(e.value.description, style: const TextStyle(color: cMuted, fontSize: 13)),
                ]),
              ),
            ]),
      ];
}

class _ModeCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, description;
  final bool on;
  final ValueChanged<bool>? onChanged;
  final List<Widget> children;
  const _ModeCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.on,
    required this.onChanged,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          color: on ? Color.alphaBlend(color.withOpacity(.08), cPanel) : cPanel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? color.withOpacity(.7) : cLine),
        ),
        child: Column(children: [
          MergeSemantics(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onChanged == null ? null : () => onChanged!(!on),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Icon(icon, size: 30, color: on ? color : cMuted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(description, style: const TextStyle(color: cMuted, fontSize: 13)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  if (onChanged != null)
                    Switch(
                      value: on,
                      onChanged: onChanged,
                      thumbColor: WidgetStatePropertyAll(on ? cBg : cMuted),
                      activeTrackColor: color,
                      inactiveTrackColor: cField,
                      trackOutlineColor: WidgetStatePropertyAll(on ? color : cLine),
                    )
                  else
                    Pill(on ? 'On' : 'Off', fg: on ? color : cMuted, border: on ? color : cLine),
                ]),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: !on
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (var i = 0; i < children.length; i++) ...[
                        if (i > 0) const SizedBox(height: 12),
                        children[i],
                      ],
                    ]),
                  ),
          ),
        ]),
      );
}
