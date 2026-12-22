import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'controller.dart';
import 'game_screen.dart';
import 'lobby_screen.dart';
import 'onboarding_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(ManhuntApp(await GameController.create()));
}

class ManhuntApp extends StatelessWidget {
  final GameController c;
  const ManhuntApp(this.c, {super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Manhunt',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: (ctx, child) => Stack(children: [child!, ToastLayer(c)]),
        home: ListenableBuilder(
          listenable: c,
          builder: (_, __) {
            final st = c.state;
            if (c.code == null || st == null) return OnboardingScreen(c);
            return st.phase == 'lobby' ? LobbyScreen(c) : GameScreen(c);
          },
        ),
      );
}

class ToastLayer extends StatelessWidget {
  final GameController c;
  const ToastLayer(this.c, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (_, __) => Positioned(
          // below the HUD and its "outside the circle" banners
          top: MediaQuery.of(context).padding.top +
              (c.state?.zone == null ? 76 : 114) +
              46 * (c.live.runners.length + (c.live.outside ? 1 : 0)),
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Column(children: [
              for (final t in c.toasts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: switch (t.kind) { 'warn' => cHunter, 'err' => cDanger, 'power' => cPowerup, _ => cText },
                    elevation: 6,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .9),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      child: Text(t.msg,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: switch (t.kind) { 'warn' || 'power' => const Color(0xFF1A0903), 'err' => Colors.white, _ => cBg })),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
}