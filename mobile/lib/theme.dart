import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Colors shared with the web app's CSS variables (frontend/src/index.css).
@immutable
class Palette extends ThemeExtension<Palette> {
  final Color surface;
  final Color line;
  final Color ink;
  final Color ink2;
  final Color muted;
  final Color brand;
  final Color brandSoft;
  final Color accentInk;
  final Color mint;
  final Color sky;
  final Color ok;
  final Color okSoft;
  final Color danger;
  final Color dangerSoft;
  final Color warn;
  final Color warnSoft;
  final Color field;
  final Color dot;
  final List<Color> bgBase; // diagonal base gradient
  final List<(Alignment, Color)> glows; // soft colored blobs on top

  const Palette({
    required this.surface,
    required this.line,
    required this.ink,
    required this.ink2,
    required this.muted,
    required this.brand,
    required this.brandSoft,
    required this.accentInk,
    required this.mint,
    required this.sky,
    required this.ok,
    required this.okSoft,
    required this.danger,
    required this.dangerSoft,
    required this.warn,
    required this.warnSoft,
    required this.field,
    required this.dot,
    required this.bgBase,
    required this.glows,
  });

  static const dark = Palette(
    surface: Color(0x8C111A38),
    line: Color(0x2494A3D6),
    ink: Color(0xFFE8ECF8),
    ink2: Color(0xFFCFD5EA),
    muted: Color(0xFF8D98B8),
    brand: Color(0xFF7C7CFF),
    brandSoft: Color(0x297C7CFF),
    accentInk: Color(0xFFC7C9FF),
    mint: Color(0xFF5EEAD4),
    sky: Color(0xFF60A5FA),
    ok: Color(0xFF34D399),
    okSoft: Color(0x1F34D399),
    danger: Color(0xFFFB7185),
    dangerSoft: Color(0x1FFB7185),
    warn: Color(0xFFFBBF24),
    warnSoft: Color(0x1FFBBF24),
    field: Color(0x99080D20),
    dot: Color(0xD9E8ECF8),
    bgBase: [Color(0xFF050A1A), Color(0xFF070D24), Color(0xFF050816)],
    glows: [
      (Alignment(-1.1, -0.9), Color(0x612563EB)),
      (Alignment(0.6, -1.2), Color(0x473B82F6)),
      (Alignment(-0.1, 0.2), Color(0x381E40AF)),
      (Alignment(1.1, 1.1), Color(0x2E5B5BF0)),
    ],
  );

  static const light = Palette(
    surface: Color(0xC7FFFFFF),
    line: Color(0x1F3C50A0),
    ink: Color(0xFF0F1A3A),
    ink2: Color(0xFF3B4768),
    muted: Color(0xFF64708F),
    brand: Color(0xFF5B5BF0),
    brandSoft: Color(0x1F6366F1),
    accentInk: Color(0xFF4338CA),
    mint: Color(0xFF14B8A6),
    sky: Color(0xFF3B82F6),
    ok: Color(0xFF059669),
    okSoft: Color(0x17059669),
    danger: Color(0xFFE11D48),
    dangerSoft: Color(0x14E11D48),
    warn: Color(0xFFD97706),
    warnSoft: Color(0x1AD97706),
    field: Color(0xFFFFFFFF),
    dot: Color(0x290F1A3A),
    bgBase: [Color(0xFFB9D3FF), Color(0xFFD6C9FF), Color(0xFFB3ECF7)],
    glows: [
      (Alignment(-1.1, -1.0), Color(0xB32563EB)),
      (Alignment(0.6, -1.2), Color(0x9EA855F7)),
      (Alignment(-0.1, 0.3), Color(0x730EA5E9)),
      (Alignment(1.1, 1.1), Color(0x9E14B8A6)),
    ],
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) => t < .5 ? this : (other as Palette? ?? this);
}

extension PaletteX on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>()!;
}

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme.fromSeed(seedColor: p.brand, brightness: b).copyWith(
    primary: p.brand,
    onPrimary: Colors.white,
    surface: b == Brightness.dark ? const Color(0xFF0F1733) : Colors.white,
    onSurface: p.ink,
    error: p.danger,
  );
  final border = BoxInputBorder(
    radius: 12,
    borderSide: BorderSide(color: p.line.withValues(alpha: p.line.a * 1.8)),
  );
  return ThemeData(
    brightness: b,
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.transparent,
    extensions: [p],
    textTheme: Typography.material2021(platform: TargetPlatform.iOS)
        .englishLike
        .apply(bodyColor: p.ink, displayColor: p.ink, fontFamily: null),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(color: p.ink, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.3),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.field,
      isDense: true,
      contentPadding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: BorderSide(color: p.brand, width: 1.6)),
      labelStyle: TextStyle(color: p.muted),
      // the label floats to the top-left INSIDE the box (see BoxInputBorder)
      floatingLabelStyle: TextStyle(color: p.ink2, fontWeight: FontWeight.w600),
      hintStyle: TextStyle(color: p.muted.withValues(alpha: .7)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.brand,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        side: BorderSide(color: p.line.withValues(alpha: p.line.a * 2)),
        minimumSize: const Size(0, 42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: b == Brightness.dark ? const Color(0xF20A1028) : const Color(0xF2FFFFFF),
      indicatorColor: p.brandSoft,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: p.ink2)),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? p.brand : p.muted),
      ),
    ),
    // every floating button: green, round, icon only
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Colors.green,
      foregroundColor: Colors.white,
      shape: CircleBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.brandSoft : p.surface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accentInk : p.ink2,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: p.line.withValues(alpha: p.line.a * 2))),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w600)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: b == Brightness.dark ? const Color(0xFF121B3D) : Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: b == Brightness.dark ? const Color(0xFF0E1534) : const Color(0xFFF7F8FF),
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerColor: p.line,
  );
}

/// Dark / light choice, remembered on the device. Default follows the phone setting.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController() : super(ThemeMode.system);
  static const _key = 'chit_theme';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(_key);
    if (v == 'light') value = ThemeMode.light;
    if (v == 'dark') value = ThemeMode.dark;
  }

  Future<void> toggle(Brightness current) async {
    value = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value == ThemeMode.light ? 'light' : 'dark');
  }
}

final themeController = ThemeController();

/// Rounded box border that keeps the floating label INSIDE the field.
///
/// OutlineInputBorder floats the label onto the top border line, which leaves it half
/// outside the box (and half over the background). Reporting isOutline = false makes
/// Flutter lay the label out like a filled field: small, at the top-left, inside.
class BoxInputBorder extends InputBorder {
  final double radius;
  const BoxInputBorder({super.borderSide = const BorderSide(), this.radius = 12});

  RRect _rrect(Rect rect) => RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  bool get isOutline => false;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  BoxInputBorder copyWith({BorderSide? borderSide}) =>
      BoxInputBorder(borderSide: borderSide ?? this.borderSide, radius: radius);

  @override
  ShapeBorder scale(double t) => BoxInputBorder(borderSide: borderSide.scale(t), radius: radius * t);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_rrect(rect).deflate(borderSide.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(_rrect(rect));

  @override
  void paint(Canvas canvas, Rect rect,
      {double? gapStart, double gapExtent = 0.0, double gapPercentage = 0.0, TextDirection? textDirection}) {
    canvas.drawRRect(_rrect(rect).deflate(borderSide.width / 2), borderSide.toPaint());
  }
}
