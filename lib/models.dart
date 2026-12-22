int _i(dynamic v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? d;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

class Player {
  final String id, name, status;
  final String? role;
  final bool connected;
  Player(this.id, this.name, this.role, this.status, this.connected);
  factory Player.fromJson(Map<String, dynamic> j) => Player(
      '${j['id']}', '${j['name'] ?? ''}', j['role'] as String?, (j['status'] ?? 'active') as String, j['connected'] != false);
}

class Config {
  final String roleMode;
  final int hunters, totalMinutes, revealMinutes;
  final bool fortnite, powerups;
  final double? zoneLat, zoneLng;
  final int zoneRadius, zoneEndPercent, powerupChance, powerupRange;
  Config.fromJson(Map<String, dynamic> j)
      : roleMode = '${j['roleMode'] ?? 'random'}',
        hunters = _i(j['hunters'], 1),
        totalMinutes = _i(j['totalMinutes'], 30),
        revealMinutes = _i(j['revealMinutes'], 5),
        fortnite = j['fortnite'] == true,
        zoneLat = (j['zoneLat'] as num?)?.toDouble(),
        zoneLng = (j['zoneLng'] as num?)?.toDouble(),
        zoneRadius = _i(j['zoneRadius'], 500),
        zoneEndPercent = _i(j['zoneEndPercent'], 20),
        powerups = j['powerups'] == true,
        powerupChance = _i(j['powerupChance'], 15),
        powerupRange = _i(j['powerupRange'], 300);
}

/// The Fortnite Mode circle. It shrinks linearly, so clients can animate it on their own.
class Zone {
  final double lat, lng, startRadius, endRadius;
  final int startsAt, smallestAt;
  Zone.fromJson(Map<String, dynamic> j)
      : lat = _d(j['lat']),
        lng = _d(j['lng']),
        startRadius = _d(j['startRadius']),
        endRadius = _d(j['endRadius']),
        startsAt = _i(j['startsAt']),
        smallestAt = _i(j['smallestAt']);

  double radiusAt(int now) {
    if (now >= smallestAt) return endRadius;
    if (now <= startsAt) return startRadius;
    return startRadius + (endRadius - startRadius) * (now - startsAt) / (smallestAt - startsAt);
  }
}

class Powerup {
  final int id;
  final String kind;
  final double lat, lng;
  Powerup.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        kind = '${j['kind']}',
        lat = _d(j['lat']),
        lng = _d(j['lng']);
}

/// Live data for this player only: exposed players and their own active effects.
class Live {
  final Map<String, RevealedLoc> runners, hunters;
  final bool outside;
  final int ghosts, shieldUntil, pingUntil;
  Live.fromJson(Map<String, dynamic> j)
      : runners = parseLocations(j['runners']),
        hunters = parseLocations(j['hunters']),
        outside = j['outside'] == true,
        ghosts = _i(j['ghosts']),
        shieldUntil = _i(j['shieldUntil']),
        pingUntil = _i(j['pingUntil']);
}

Map<String, RevealedLoc> parseLocations(dynamic d) => {
      for (final e in Map<String, dynamic>.from(d ?? {}).entries)
        e.key: RevealedLoc.fromJson(Map<String, dynamic>.from(e.value))
    };

class GameState {
  final String code, phase, hostId;
  final String? winner;
  final List<Player> players;
  final Config config;
  final int serverNow, endsAt, nextRevealAt;
  final bool revealing;
  final Zone? zone;
  final List<Powerup> powerups;
  GameState(this.code, this.phase, this.hostId, this.winner, this.players, this.config, this.serverNow,
      this.endsAt, this.nextRevealAt, this.revealing, this.zone, this.powerups);
  factory GameState.fromJson(Map<String, dynamic> j) => GameState(
        '${j['code']}',
        '${j['phase']}',
        '${j['hostId']}',
        j['winner'] as String?,
        ((j['players'] ?? []) as List).map((e) => Player.fromJson(Map<String, dynamic>.from(e))).toList(),
        Config.fromJson(Map<String, dynamic>.from(j['config'] ?? {})),
        _i(j['serverNow']),
        _i(j['endsAt']),
        _i(j['nextRevealAt']),
        j['revealing'] == true,
        j['zone'] == null ? null : Zone.fromJson(Map<String, dynamic>.from(j['zone'])),
        ((j['powerups'] ?? []) as List).map((e) => Powerup.fromJson(Map<String, dynamic>.from(e))).toList(),
      );
}

class Fix {
  final double lat, lng, accuracy;
  final int ts, recv;
  Fix(this.lat, this.lng, this.accuracy, this.ts, this.recv);
}

class RevealedLoc {
  final double lat, lng;
  final double? accuracy;
  final String name;
  final bool stale;
  RevealedLoc(this.lat, this.lng, this.accuracy, this.name, this.stale);
  factory RevealedLoc.fromJson(Map<String, dynamic> j) => RevealedLoc(_d(j['lat']), _d(j['lng']),
      j['accuracy'] == null ? null : _d(j['accuracy']), '${j['name'] ?? ''}', j['stale'] == true);
}

class ToastMsg {
  final String msg, kind;
  ToastMsg(this.msg, this.kind);
}

String fmtDist(num m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(m < 10000 ? 2 : 1)} km';

String fmtMs(num ms) {
  final t = (ms <= 0 ? 0 : (ms / 1000).ceil()).toInt();
  final h = t ~/ 3600, m = (t % 3600) ~/ 60, s = t % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}