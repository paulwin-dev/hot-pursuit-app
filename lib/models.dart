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
  Config(this.roleMode, this.hunters, this.totalMinutes, this.revealMinutes);
  factory Config.fromJson(Map<String, dynamic> j) =>
      Config('${j['roleMode'] ?? 'random'}', _i(j['hunters'], 1), _i(j['totalMinutes'], 30), _i(j['revealMinutes'], 5));
}

class GameState {
  final String code, phase, hostId;
  final String? winner;
  final List<Player> players;
  final Config config;
  final int serverNow, endsAt, nextRevealAt;
  final bool revealing;
  GameState(this.code, this.phase, this.hostId, this.winner, this.players, this.config, this.serverNow,
      this.endsAt, this.nextRevealAt, this.revealing);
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

String fmtMs(num ms) {
  final t = (ms <= 0 ? 0 : (ms / 1000).ceil()).toInt();
  final h = t ~/ 3600, m = (t % 3600) ~/ 60, s = t % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}