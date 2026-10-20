import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'models.dart';
import 'theme.dart';

const _revealNotificationChannelId = 'location_reveals_v1';
final _revealVibrationPattern = Int64List.fromList([0, 500, 250, 500]);

class GameController extends ChangeNotifier {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static bool _notificationsAvailable = false;

  final SharedPreferences prefs;
  late final String pid;
  late final io.Socket socket;

  String view = 'home'; // home | code | name (onboarding only)
  String? mode; // host | join
  String? pendingCode;
  String? code;
  GameState? state;
  int offset = 0;
  Fix? fix;
  String? gpsErr;
  Map<String, RevealedLoc> locations = {};
  int? lastRevealAt;
  bool announced = false;
  final List<ToastMsg> toasts = [];
  bool _entering = false;
  StreamSubscription<Position>? _sub;

  GameController._(this.prefs) {
    final rnd = Random();
    pid = prefs.getString('mh_pid') ??
        'p${List.generate(10, (_) => rnd.nextInt(36).toRadixString(36)).join()}${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    prefs.setString('mh_pid', pid);
  }

  static Future<GameController> create() async {
    _notificationsAvailable = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (_notificationsAvailable) {
      await _notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      await _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            AndroidNotificationChannel(
              _revealNotificationChannelId,
              'Location reveals',
              description: 'Alerts when player locations are revealed',
              importance: Importance.high,
              enableVibration: true,
              vibrationPattern: _revealVibrationPattern,
            ),
          );
    }
    final c = GameController._(await SharedPreferences.getInstance());
    c._connect();
    return c;
  }

  // ---- derived ----
  Player? get me => state?.players.where((p) => p.id == pid).firstOrNull;
  bool get isHost => state != null && state!.hostId == pid;
  bool get canSee =>
      me != null && (me!.role == 'hunter' || me!.status == 'caught');
  String get savedName => prefs.getString('mh_name') ?? '';
  String get shareUrl => '$kApiUrl/?code=${state?.code ?? code ?? ''}';
  int get now => DateTime.now().millisecondsSinceEpoch + offset;

  ({String text, String kind}) get gps {
    if (gpsErr != null) return (text: gpsErr!, kind: 'bad');
    if (fix == null) return (text: 'Finding GPS…', kind: '');
    return (
      text: 'GPS ±${fix!.accuracy.round()} m',
      kind: fix!.accuracy <= 20 ? 'ok' : ''
    );
  }

  // ---- toasts ----
  void toast(String msg, [String kind = '']) {
    final t = ToastMsg(msg, kind);
    toasts.add(t);
    notifyListeners();
    Timer(const Duration(milliseconds: 4500), () {
      toasts.remove(t);
      notifyListeners();
    });
    if (kind == 'warn') HapticFeedback.vibrate();
  }

  // ---- onboarding nav ----
  void goto(String v) {
    view = v;
    notifyListeners();
  }

  void goJoin() {
    mode = 'join';
    goto('code');
  }

  void goHost() {
    mode = 'host';
    goto('name');
  }

  void submitCode(String raw) {
    final c = raw.trim().toUpperCase();
    if (c.length != 4) return toast('Enter the 4-letter code', 'err');
    pendingCode = c;
    goto('name');
  }

  void submitName(String raw) {
    final name = raw.trim();
    if (name.isEmpty) return toast('Enter a name', 'err');
    prefs.setString('mh_name', name);
    if (mode == 'host') {
      _enter('game:create', {'name': name, 'playerId': pid});
    } else {
      _enter('game:join', {'code': pendingCode, 'name': name, 'playerId': pid});
    }
  }

  // ---- socket ----
  void _connect() {
    socket = io.io(
        kApiUrl,
        io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .setExtraHeaders({'ngrok-skip-browser-warning': 'true'})
            .disableAutoConnect()
            .build());

    socket.onConnect((_) {
      final saved = prefs.getString('mh_code');
      if (saved != null && saved.isNotEmpty) {
        _enter('game:join', {'code': saved, 'playerId': pid, 'name': savedName},
            restoring: true);
      }
    });

    socket.on('state', (d) {
      if (code == null && !_entering) return;
      final st = GameState.fromJson(Map<String, dynamic>.from(d));
      code ??= st.code;
      state = st;
      offset = st.serverNow - DateTime.now().millisecondsSinceEpoch;
      if (me == null) return leaveLocal();
      if (st.phase == 'playing') {
        WakelockPlus.enable();
        if (!announced) {
          announced = true;
          toast(
              me!.role == 'hunter'
                  ? 'You are a hunter. Find the runners.'
                  : 'You are a runner. Stay hidden.',
              'warn');
        }
      } else if (st.phase == 'ended') {
        WakelockPlus.disable();
      }
      notifyListeners();
    });

    socket.on('location:request',
        (_) async => socket.emit('location:report', await _gather()));
    socket.on('reveal:notice', (_) => toast('Location revealed', 'warn'));
    socket.on('locations:revealed', (d) {
      final m = Map<String, dynamic>.from(d);
      locations = {
        for (final e in Map<String, dynamic>.from(m['locations'] ?? {}).entries)
          e.key: RevealedLoc.fromJson(Map<String, dynamic>.from(e.value))
      };
      lastRevealAt = (m['at'] as num?)?.toInt();
      notifyListeners();
      if (m['quiet'] != true) {
        toast('Locations revealed');
        _showRevealNotification();
      }
    });

    socket.connect();
  }

  void _enter(String ev, Map<String, dynamic> payload,
      {bool restoring = false}) {
    _entering = true;
    socket.emitWithAck(ev, payload, ack: (res) {
      final r = res is List && res.isNotEmpty ? res.first : res;
      if (r is! Map || r['ok'] != true) {
        _entering = false;
        if (restoring) {
          prefs.remove('mh_code');
          view = 'home';
          notifyListeners();
        } else {
          toast(
              (r is Map ? r['error'] : null)?.toString() ??
                  'Something went wrong',
              'err');
        }
        return;
      }
      _entering = false;
      code = '${r['code']}';
      prefs.setString('mh_code', code!);
      startWatch();
      notifyListeners();
    });
  }

  void leave() =>
      socket.emitWithAck('game:leave', {}, ack: (_) => leaveLocal());

  void leaveLocal() {
    prefs.remove('mh_code');
    code = null;
    state = null;
    announced = false;
    locations = {};
    lastRevealAt = null;
    view = 'home';
    WakelockPlus.disable();
    notifyListeners();
  }

  // ---- lobby / game actions ----
  void setRole(String id, String role) =>
      socket.emit('lobby:setRole', {'playerId': id, 'role': role});
  void randomize() => socket.emit('lobby:randomize');

  void sendConfig({String? roleMode, int? hunters, int? total, int? reveal}) {
    final c = state!.config;
    socket.emit('lobby:config', {
      'roleMode': roleMode ?? c.roleMode,
      'hunters': hunters ?? c.hunters,
      'totalMinutes': total ?? c.totalMinutes,
      'revealMinutes': reveal ?? c.revealMinutes,
    });
  }

  void start() => socket.emitWithAck('game:start', {}, ack: (r) {
        if (r is Map && r['ok'] != true) toast('${r['error']}', 'err');
      });
  void endGame() => socket.emit('game:end');
  void caught() => socket.emitWithAck('runner:caught', {}, ack: (r) {
        if (r is Map && r['ok'] == true)
          toast('You are out. You can still follow the hunt.');
      });

  // ---- geolocation ----
  Future<void> startWatch() async {
    if (_sub != null) return;
    if (_notificationsAvailable && !await _requestNotificationPermission()) {
      toast('Enable notifications to get reveal alerts', 'warn');
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      gpsErr = 'GPS unavailable';
      return notifyListeners();
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied)
      perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      gpsErr = 'Location permission denied';
      return notifyListeners();
    }
    final LocationSettings settings = defaultTargetPlatform ==
            TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 0,
            intervalDuration: const Duration(seconds: 2),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Manhunt',
              notificationText: 'Sharing your location with the game',
              enableWakeLock: true,
              setOngoing: true,
              notificationChannelName: 'Manhunt location sharing',
            ))
        : AppleSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 0,
            pauseLocationUpdatesAutomatically: false,
            showBackgroundLocationIndicator: true,
            allowBackgroundLocationUpdates: true);
    _sub = Geolocator.getPositionStream(locationSettings: settings).listen((p) {
      fix = Fix(
          p.latitude,
          p.longitude,
          p.accuracy,
          p.timestamp.millisecondsSinceEpoch,
          DateTime.now().millisecondsSinceEpoch);
      gpsErr = null;
      notifyListeners();
    }, onError: (_) {
      gpsErr = 'No GPS signal';
      notifyListeners();
    });
  }

  Future<bool> _requestNotificationPermission() async {
    if (!_notificationsAvailable) return true;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final granted = await _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      return granted ?? true;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final granted = await _notifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true);
      return granted ?? false;
    }
    return true;
  }

  Future<void> _showRevealNotification() async {
    if (!_notificationsAvailable) return;
    await _notifications.show(
      id: 1,
      title: 'Locations revealed',
      body: 'Player locations are now visible.',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _revealNotificationChannelId,
          'Location reveals',
          channelDescription: 'Alerts when player locations are revealed',
          importance: Importance.high,
          priority: Priority.high,
          enableVibration: true,
          vibrationPattern: _revealVibrationPattern,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: false,
        ),
      ),
    );
  }

  /// Wait up to 6s for the most accurate fresh fix (stops early at <=10 m).
  Future<Map<String, dynamic>> _gather() async {
    final t0 = DateTime.now().millisecondsSinceEpoch;
    Fix? best;
    while (true) {
      await Future.delayed(const Duration(milliseconds: 250));
      final f = fix;
      if (f != null &&
          f.recv >= t0 - 3000 &&
          (best == null || f.accuracy < best.accuracy)) best = f;
      if ((best != null && best.accuracy <= 10) ||
          DateTime.now().millisecondsSinceEpoch - t0 > 6000) {
        final o = best ?? fix;
        return o == null
            ? {'error': 'no_fix'}
            : {'lat': o.lat, 'lng': o.lng, 'accuracy': o.accuracy, 'ts': o.ts};
      }
    }
  }
}
