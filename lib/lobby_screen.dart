import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'controller.dart';
import 'mode_settings.dart';
import 'models.dart';
import 'theme.dart';

class LobbyScreen extends StatelessWidget {
  final GameController c;
  const LobbyScreen(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = c.state!, cfg = st.config, host = c.isHost;
    final manual = cfg.roleMode == 'manual';
    final g = c.gps;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 28, 20, 40), children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Game code', style: TextStyle(color: cMuted)),
                    Text(st.code,
                        style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, height: 1, color: cHunter)),
                    Text(c.shareUrl.replaceFirst(RegExp(r'^https?://'), ''),
                        style: const TextStyle(color: cMuted, fontSize: 13)),
                  ]),
                ),
                const SizedBox(width: 16),
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(8),
                  child: QrImageView(
                    data: c.shareUrl,
                    size: 132,
                    padding: EdgeInsets.zero,
                    backgroundColor: Colors.white,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                  ),
                ),
              ]),
              const SizedBox(height: 18),
              Panel(children: [
                const Text('Settings', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                _seg(cfg.roleMode, host),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (!manual) ...[
                    Expanded(
                        child: NumField('Hunters', cfg.hunters, host, (v) => c.sendConfig({'hunters': v}))),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                      child: NumField('Total time (min)', cfg.totalMinutes, host, (v) => c.sendConfig({'totalMinutes': v}))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: NumField('Reveal every (min)', cfg.revealMinutes, host, (v) => c.sendConfig({'revealMinutes': v}))),
                ]),
                if (host && manual) AppButton('Shuffle roles', c.randomize, kind: BtnKind.ghost),
              ]),
              const SizedBox(height: 18),
              ModeSettings(c),
              const SizedBox(height: 18),
              Panel(children: [
                Text('Players (${st.players.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                for (final p in st.players) _playerRow(p, st, manual && host, manual),
              ]),
              const SizedBox(height: 18),
              if (host)
                AppButton('Start game', c.start, kind: BtnKind.primary)
              else
                const Center(child: Text('Waiting for the host to start.', style: TextStyle(color: cMuted))),
              const SizedBox(height: 12),
              Align(alignment: Alignment.centerLeft, child: _gpsPill(g)),
              const SizedBox(height: 12),
              AppButton('Leave game', c.leave, kind: BtnKind.ghost),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _seg(String mode, bool host) {
    Widget b(String m, String label) => Expanded(
          child: InkWell(
            onTap: host ? () => c.sendConfig({'roleMode': m}) : null,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              alignment: Alignment.center,
              color: mode == m ? cText : Colors.transparent,
              child: Text(label,
                  style: TextStyle(fontWeight: FontWeight.w600, color: mode == m ? cBg : cMuted)),
            ),
          ),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: cLine, width: 2), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [b('random', 'Random roles'), b('manual', 'Pick roles')]),
      ),
    );
  }

  Widget _playerRow(Player p, GameState st, bool editable, bool manual) {
    Widget? role;
    if (editable) {
      role = DropdownButton<String>(
        value: p.role ?? '',
        underline: const SizedBox(),
        dropdownColor: cPanel,
        items: const [
          DropdownMenuItem(value: '', child: Text('Unassigned')),
          DropdownMenuItem(value: 'hunter', child: Text('Hunter')),
          DropdownMenuItem(value: 'runner', child: Text('Runner')),
        ],
        onChanged: (v) => c.setRole(p.id, v ?? ''),
      );
    } else if (manual && p.role != null) {
      final h = p.role == 'hunter';
      role = Pill(p.role!,
          bg: h ? cHunter : cRunner, border: h ? cHunter : cRunner, fg: h ? const Color(0xFF1A0903) : const Color(0xFF04211D));
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 0),
      decoration: BoxDecoration(border: Border.all(color: cLine), borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: p.connected ? cRunner : cCaught)),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (p.id == st.hostId) const TextSpan(text: ' (host)', style: TextStyle(color: cMuted, fontSize: 13)),
            ]),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (role != null) role,
      ]),
    );
  }

  Widget _gpsPill(({String text, String kind}) g) => Pill(g.text,
      fg: g.kind == 'ok' ? cRunner : g.kind == 'bad' ? cHunter : cMuted,
      border: g.kind == 'ok' ? cRunner : g.kind == 'bad' ? cHunter : cLine);
}

/// Numeric field that commits on blur / submit (like the web `onchange`).
class NumField extends StatefulWidget {
  final String label;
  final int value;
  final bool enabled;
  final ValueChanged<int> onCommit;
  const NumField(this.label, this.value, this.enabled, this.onCommit, {super.key});
  @override
  State<NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<NumField> {
  late final ctrl = TextEditingController(text: '${widget.value}');
  late final FocusNode focus = FocusNode()..addListener(() => !focus.hasFocus ? _commit() : null);

  void _commit() {
    final v = int.tryParse(ctrl.text);
    if (v != null && v != widget.value) widget.onCommit(v);
  }

  @override
  void didUpdateWidget(NumField old) {
    super.didUpdateWidget(old);
    if (!focus.hasFocus && ctrl.text != '${widget.value}') ctrl.text = '${widget.value}';
  }

  @override
  void dispose() {
    ctrl.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.label, style: const TextStyle(fontSize: 13, color: cMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          focusNode: focus,
          enabled: widget.enabled,
          keyboardType: TextInputType.number,
          style: const TextStyle(fontSize: 18),
          decoration: const InputDecoration(contentPadding: EdgeInsets.all(10)),
          onSubmitted: (_) => _commit(),
        ),
      ]);
}