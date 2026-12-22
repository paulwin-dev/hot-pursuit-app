import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Override for local testing: --dart-define=API_URL=http://localhost:3000
const kApiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://hot-pursuit-api.onrender.com');

const cBg = Color(0xFF0F1724);
const cPanel = Color(0xFF17233A);
const cLine = Color(0xFF2A3B5C);
const cText = Color(0xFFE8EEFC);
const cMuted = Color(0xFF8FA0C4);
const cHunter = Color(0xFFFF5D3A);
const cRunner = Color(0xFF35D6C4);
const cCaught = Color(0xFF7D8799);
const cMe = Color(0xFF4D8DFF);
const cField = Color(0xFF0B1220);
const cDanger = Color(0xFFB3261E);
const cZone = Color(0xFFA77BFF);
const cPowerup = Color(0xFFFFC94D);

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: 2));
  return base.copyWith(
    scaffoldBackgroundColor: cBg,
    colorScheme: const ColorScheme.dark(primary: cHunter, surface: cPanel),
    textTheme: GoogleFonts.archivoTextTheme(base.textTheme)
        .apply(bodyColor: cText, displayColor: cText),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cField,
      contentPadding: const EdgeInsets.all(14),
      border: border(cLine),
      enabledBorder: border(cLine),
      disabledBorder: border(cLine),
      focusedBorder: border(cMe),
      hintStyle: const TextStyle(color: Color(0xFF6B7A99)),
    ),
  );
}

enum BtnKind { normal, primary, danger, ghost }

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final BtnKind kind;
  final bool small;
  const AppButton(this.label, this.onPressed,
      {super.key, this.kind = BtnKind.normal, this.small = false});

  @override
  Widget build(BuildContext context) {
    final (bg, fg, bd) = switch (kind) {
      BtnKind.primary => (cHunter, const Color(0xFF1A0903), cHunter),
      BtnKind.danger => (cDanger, Colors.white, cDanger),
      BtnKind.ghost => (Colors.transparent, cMuted, Colors.transparent),
      BtnKind.normal => (cPanel, cText, cLine),
    };
    final ghost = kind == BtnKind.ghost;
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledForegroundColor: fg.withOpacity(.5),
          padding: EdgeInsets.all(small
              ? 8
              : ghost
                  ? 12
                  : 16),
          side: BorderSide(color: bd, width: 2),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: TextStyle(
              fontWeight: ghost ? FontWeight.w600 : FontWeight.w700,
              fontSize: small
                  ? 13
                  : ghost
                      ? 15
                      : 18),
        ),
        child: Text(label),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color? bg, fg, border;
  const Pill(this.text, {super.key, this.bg, this.fg, this.border});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: border ?? cLine)),
        child: Text(text,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fg ?? cMuted)),
      );
}

class Panel extends StatelessWidget {
  final List<Widget> children;
  const Panel({super.key, required this.children});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: cPanel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cLine)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                children[i]
              ]
            ]),
      );
}
