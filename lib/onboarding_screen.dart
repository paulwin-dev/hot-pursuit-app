import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'controller.dart';
import 'theme.dart';

class OnboardingScreen extends StatefulWidget {
  final GameController c;
  const OnboardingScreen(this.c, {super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final code = TextEditingController();
  late final name = TextEditingController(text: widget.c.savedName);

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return PopScope(
      canPop: c.view == 'home',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) c.goto('home');
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(padding: const EdgeInsets.fromLTRB(20, 28, 20, 40), child: _body(c)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _back(GameController c) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
            onPressed: () => c.goto('home'),
            style: TextButton.styleFrom(foregroundColor: cMuted, padding: EdgeInsets.zero),
            child: const Text('Back', style: TextStyle(fontSize: 16))),
      );

  Widget _body(GameController c) {
    switch (c.view) {
      case 'code':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _back(c),
          const SizedBox(height: 18),
          const Text('Enter game code', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 18),
          TextField(
            controller: code,
            autofocus: true,
            maxLength: 4,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')), UpperCaseFormatter()],
            style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800, letterSpacing: 12),
            decoration: const InputDecoration(hintText: 'ABCD', counterText: ''),
            onSubmitted: c.submitCode,
          ),
          const SizedBox(height: 18),
          AppButton('Continue', () => c.submitCode(code.text), kind: BtnKind.primary),
        ]);
      case 'name':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _back(c),
          const SizedBox(height: 18),
          Text(c.mode == 'join' && c.pendingCode != null ? 'Your name · ${c.pendingCode}' : 'Your name',
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 18),
          TextField(
            controller: name,
            autofocus: true,
            maxLength: 20,
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(hintText: 'Name', counterText: ''),
            onSubmitted: c.submitName,
          ),
          const SizedBox(height: 18),
          AppButton('Continue', () => c.submitName(name.text), kind: BtnKind.primary),
        ]);
      default:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 48),
          const Text('Man\nhunt',
              style: TextStyle(fontSize: 96, fontWeight: FontWeight.w900, height: .82, letterSpacing: -2, color: cHunter)),
          const SizedBox(height: 18),
          const SizedBox(
              width: 280,
              child: Text('Real-world tag with a live map. Runners hide, hunters get their positions every few minutes.',
                  style: TextStyle(color: cMuted, fontSize: 17, height: 1.45))),
          const Spacer(),
          AppButton('Join game', c.goJoin, kind: BtnKind.primary),
          const SizedBox(height: 12),
          AppButton('Host game', c.goHost),
        ]);
    }
  }
}

class UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) =>
      n.copyWith(text: n.text.toUpperCase());
}