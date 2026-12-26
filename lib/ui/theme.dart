import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'highlight.dart';
import 'motion.dart';

/// Colour carries meaning throughout the app: green is money coming to you and
/// rust is money you owe. Things only you can see are brown and carry a lock.
/// Everything else is ink on white tiles over a quiet grey, like a photo studio.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.canvas,
    required this.surface,
    required this.sunken,
    required this.line,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.jade,
    required this.jadeSoft,
    required this.orange,
    required this.orangeSoft,
    required this.own,
    required this.ownSoft,
    required this.chart,
    required this.chartSoft,
    required this.stage,
    required this.onInk,
    required this.pick,
    required this.lift,
  });

  final Color canvas, surface, sunken, line, ink, muted, faint;
  final Color jade, jadeSoft, orange, orangeSoft;

  /// Private debts, contacts and anything else that is yours alone.
  final Color own, ownSoft;

  /// Spending charts. Kept apart from green and rust, which mean who owes whom.
  final Color chart, chartSoft;

  /// Behind the wooden people in round pictures.
  final Color stage;

  /// Text on top of an ink-coloured button.
  final Color onInk;

  /// The tab or option you're on, on a white tile and in a groove. Quiet on
  /// purpose: black is kept for the thing to press.
  final Color pick, lift;

  static const light = Palette(
    canvas: Color(0xFFEDEDED),
    surface: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3EFEB),
    line: Color(0xFFECE7E2),
    ink: Color(0xFF141213),
    muted: Color(0xFF6A6058),
    faint: Color(0xFF6F655D),
    jade: Color(0xFF2A6B45),
    jadeSoft: Color(0xFFDFEDE4),
    orange: Color(0xFFB4431C),
    orangeSoft: Color(0xFFF8E3D9),
    own: Color(0xFF6E4A30),
    ownSoft: Color(0xFFF3EFEB),
    chart: Color(0xFF3D3530),
    chartSoft: Color(0xFFDAD3CC),
    stage: Color(0xFFE6DBCE),
    onInk: Color(0xFFFFFFFF),
    pick: Color(0xFFF1ECE7),
    lift: Color(0xFFFFFFFF),
  );

  static const dark = Palette(
    canvas: Color(0xFF141211),
    surface: Color(0xFF211E1C),
    sunken: Color(0xFF2D2926),
    line: Color(0xFF37322E),
    ink: Color(0xFFF5F1ED),
    muted: Color(0xFFBBB1A8),
    faint: Color(0xFFA1978E),
    jade: Color(0xFF83CB9F),
    jadeSoft: Color(0xFF203629),
    orange: Color(0xFFF39C77),
    orangeSoft: Color(0xFF44281C),
    own: Color(0xFFDDBE9F),
    ownSoft: Color(0xFF2D2926),
    chart: Color(0xFFD8CEC5),
    chartSoft: Color(0xFF4A433D),
    stage: Color(0xFF574A3F),
    onInk: Color(0xFF141211),
    pick: Color(0xFF3B3531),
    lift: Color(0xFF4A433D),
  );

  /// Green when money is coming in, rust when it's going out.
  Color forAmount(int minor) => minor > 0
      ? jade
      : minor < 0
      ? orange
      : muted;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      sunken: mix(sunken, other.sunken),
      line: mix(line, other.line),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      faint: mix(faint, other.faint),
      jade: mix(jade, other.jade),
      jadeSoft: mix(jadeSoft, other.jadeSoft),
      orange: mix(orange, other.orange),
      orangeSoft: mix(orangeSoft, other.orangeSoft),
      own: mix(own, other.own),
      ownSoft: mix(ownSoft, other.ownSoft),
      chart: mix(chart, other.chart),
      chartSoft: mix(chartSoft, other.chartSoft),
      stage: mix(stage, other.stage),
      onInk: mix(onInk, other.onInk),
      pick: mix(pick, other.pick),
      lift: mix(lift, other.lift),
    );
  }
}

const _fallback = ['Signs', 'Symbols'];

/// Text styles. Headings and totals have a font of their own; names, amounts in
/// lists and everything else share a plain one.
abstract final class Type {
  /// Phones and the website are set in different fonts. True on a wide window.
  static bool wide = false;

  static TextStyle _head(double phone, double web) => TextStyle(
    fontFamily: wide ? 'ArchivoWide' : 'Eczar',
    fontFamilyFallback: _fallback,
    fontWeight: FontWeight.w500,
    fontSize: wide ? web : phone,
    letterSpacing: wide ? web * -0.015 : phone * -0.02,
    height: 1.16,
    leadingDistribution: TextLeadingDistribution.even,
  );

  static TextStyle _text(double size, FontWeight weight, [double height = 1.3]) => TextStyle(
    fontFamily: wide ? 'Archivo' : 'Hanken',
    fontFamilyFallback: _fallback,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: weight,
    fontSize: size,
    height: height,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  static TextStyle get huge => _head(46, 40);
  static TextStyle get headline => _head(26, 40);
  static TextStyle get title => _head(28, 26);
  static TextStyle get amountBig => _head(22, 20);
  static TextStyle get heading => _head(21, 19);

  // Light and small, so the amounts and the pictures speak first. What someone
  // reads for is medium, only amounts and buttons are bolder.
  static TextStyle get amount => _text(17, FontWeight.w600, 1.2);
  static TextStyle get button => _text(16, FontWeight.w600, 1.25);
  static TextStyle get strong => _text(16, FontWeight.w500, 1.25);
  static TextStyle get body => _text(16, FontWeight.w400);
  static TextStyle get smallStrong => _text(14, FontWeight.w600);
  static TextStyle get small => _text(wide ? 14 : 13.5, FontWeight.w400);
  static TextStyle get tiny => _text(12.5, FontWeight.w400);
}

/// Clear bars at the top and bottom of the phone, with icons that show up on a
/// light or dark page.
SystemUiOverlayStyle barsFor(Brightness page) {
  final icons = page == Brightness.light ? Brightness.dark : Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: page,
    statusBarIconBrightness: icons,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
  );
}

/// Tiles, and the smaller things inside them.
const corner = 28.0;
const smallCorner = 18.0;

/// Widest the website gets before it keeps its margins.
const siteWidth = 1560.0;

/// How wide a window has to be to get the website instead of the phone's layout.
const siteFrom = 960.0;

extension PaletteOf on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;

  /// Wide enough for the website: tabs along the top and two columns.
  bool get wide => MediaQuery.sizeOf(this).width >= siteFrom;
}

/// A soft, borderless box that gets an outline once you're typing in it. The
/// label stays inside.
class _SoftBox extends OutlineInputBorder {
  const _SoftBox({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  _SoftBox copyWith({BorderSide? borderSide, BorderRadius? borderRadius, double? gapPadding}) =>
      _SoftBox(borderSide: borderSide ?? this.borderSide, borderRadius: borderRadius ?? this.borderRadius);

  @override
  _SoftBox scale(double t) => _SoftBox(borderSide: borderSide.scale(t), borderRadius: borderRadius * t);

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);
}

InputDecorationThemeData _inputs(Palette p, Color fill) {
  _SoftBox box(Color color, [double width = 0]) => _SoftBox(
    borderRadius: BorderRadius.circular(24),
    borderSide: width == 0 ? BorderSide.none : BorderSide(color: color, width: width),
  );
  return InputDecorationThemeData(
    filled: true,
    fillColor: fill,
    hoverColor: Colors.transparent,
    hintStyle: Type.body.copyWith(color: p.faint),
    labelStyle: Type.body.copyWith(color: p.muted),
    helperStyle: Type.small.copyWith(color: p.muted),
    errorStyle: Type.small.copyWith(color: p.orange),
    helperMaxLines: 3,
    errorMaxLines: 3,
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    constraints: const BoxConstraints(minHeight: 56),
    border: box(p.line),
    enabledBorder: box(p.line),
    focusedBorder: box(p.ink, 1.8),
    errorBorder: box(p.orange, 1.4),
    focusedErrorBorder: box(p.orange, 1.8),
  );
}

ChipThemeData _chips(Palette p, Color fill) => ChipThemeData(
  backgroundColor: fill,
  selectedColor: p.surface,
  // An outline says which one is chosen. Black is for the button that saves it.
  side: WidgetStateBorderSide.resolveWith(
    (s) => BorderSide(
      color: s.contains(WidgetState.selected) ? p.ink : Colors.transparent,
      width: 1.8,
      strokeAlign: BorderSide.strokeAlignInside,
    ),
  ),
  labelStyle: Type.smallStrong.copyWith(color: p.ink),
  secondaryLabelStyle: Type.smallStrong.copyWith(color: p.ink),
  showCheckmark: false,
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
  shape: const StadiumBorder(),
);

/// For boxes and choices on a white sheet or tile, where white ones would
/// disappear.
class OnTile extends StatelessWidget {
  const OnTile({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: _inputs(c, c.sunken),
        chipTheme: _chips(c, c.sunken),
        // They're as grey as the light under the mouse already.
        hoverColor: c.ink.withValues(alpha: 0.05),
      ),
      child: child,
    );
  }
}

ThemeData buildTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.ink,
    onPrimary: p.onInk,
    primaryContainer: p.sunken,
    onPrimaryContainer: p.ink,
    secondary: p.jade,
    onSecondary: p.onInk,
    secondaryContainer: p.sunken,
    onSecondaryContainer: p.ink,
    tertiary: p.own,
    onTertiary: p.onInk,
    tertiaryContainer: p.ownSoft,
    onTertiaryContainer: p.own,
    error: p.orange,
    onError: p.onInk,
    surface: p.surface,
    onSurface: p.ink,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface,
    surfaceContainerHighest: p.sunken,
    outline: p.faint,
    outlineVariant: p.line,
    inverseSurface: p.ink,
    onInverseSurface: p.onInk,
    inversePrimary: p.canvas,
    surfaceTint: Colors.transparent,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.canvas,
    fontFamily: Type.body.fontFamily,
    fontFamilyFallback: _fallback,
    hoverColor: p.sunken.withValues(alpha: 0.6),
    focusColor: p.sunken,
    highlightColor: p.ink.withValues(alpha: 0.05),
    splashColor: p.ink.withValues(alpha: 0.07),
    extensions: [p],
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: PageTransitionsTheme(builders: {for (final p in TargetPlatform.values) p: const SoftPages()}),
    visualDensity: VisualDensity.standard,
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: p.ink, size: 22),
    textTheme: TextTheme(
      displaySmall: Type.huge,
      headlineSmall: Type.title,
      titleLarge: Type.heading,
      titleMedium: Type.strong,
      titleSmall: Type.smallStrong,
      bodyLarge: Type.body,
      bodyMedium: Type.small,
      bodySmall: Type.tiny,
      labelLarge: Type.button,
      labelMedium: Type.smallStrong,
      labelSmall: Type.tiny,
    ).apply(bodyColor: p.ink, displayColor: p.ink),
    appBarTheme: AppBarThemeData(
      backgroundColor: p.canvas,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 6,
      toolbarHeight: 64,
      titleTextStyle: Type.heading.copyWith(color: p.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        textStyle: Type.button,
        shape: const StadiumBorder(),
        disabledBackgroundColor: p.sunken,
        disabledForegroundColor: p.faint,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        textStyle: Type.button,
        side: BorderSide(color: Color.lerp(p.line, p.muted, 0.3)!, width: 1.5),
        shape: const StadiumBorder(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.ink,
        textStyle: Type.button,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        // No pill out of nowhere: words get a line, signs move. See highlight.dart. The
        // words are cut off at the shape, so it can't be round.
        shape: const RoundedRectangleBorder(),
        overlayColor: Colors.transparent,
        foregroundBuilder: lineUnder,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(48, 48),
        overlayColor: Colors.transparent,
      ).copyWith(foregroundBuilder: signMoves),
    ),
    inputDecorationTheme: _inputs(p, p.surface),
    chipTheme: _chips(p, p.surface),
    switchTheme: SwitchThemeData(
      // What they are in lights up already.
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.onInk : p.faint),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.ink : p.sunken),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.ink : p.line),
    ),
    checkboxTheme: CheckboxThemeData(
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      side: BorderSide(color: p.faint, width: 1.6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
    ),
    // Sheets float over the page as a card of their own, see showSheet.
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      showDragHandle: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(34)),
      titleTextStyle: Type.heading.copyWith(color: p.ink),
      contentTextStyle: Type.body.copyWith(color: p.muted),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      elevation: 10,
      shadowColor: const Color(0x55000000),
      // In the dark there's no shadow to tell it from the tile below.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: brightness == Brightness.dark ? BorderSide(color: p.faint.withValues(alpha: 0.6)) : BorderSide.none,
      ),
      textStyle: Type.body.copyWith(color: p.ink),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.ink,
      contentTextStyle: Type.smallStrong.copyWith(color: p.onInk),
      actionTextColor: p.ink,
      actionBackgroundColor: p.onInk,
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.fromLTRB(12, 5, 12, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.ink,
      unselectedLabelColor: p.muted,
      labelStyle: Type.smallStrong,
      unselectedLabelStyle: Type.small,
      indicatorColor: p.ink,
      dividerColor: p.line,
      tabAlignment: TabAlignment.start,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      textStyle: Type.tiny.copyWith(color: p.onInk),
      // Not while the mouse is only passing by.
      waitDuration: const Duration(milliseconds: 350),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.ink),
  );
}
