import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ticket_model.dart';
import '../../../domain/models/user_model.dart';

/// Official Pocket UDI (ESCOM - IPN) design tokens and Material 3 themes
/// matched directly to the Pocket UDI Figma specification.
class EscomTheme {
  const EscomTheme._();

  /// Deep Navy primary brand color (`#09184D`).
  static const Color escomBlue = Color(0xFF09184D);

  /// Active navigation item pill navy (`#203574`).
  static const Color navSelectedNavy = Color(0xFF203574);

  /// Primary interactive CTA electric blue (`#2563EB`).
  static const Color escomCyan = Color(0xFF2563EB);

  /// Soft periwinkle blue surface tint (`#E7EEFF`).
  static const Color softBlue = Color(0xFFE7EEFF);

  /// Dashed border & soft accent blue (`#AEC3F4`).
  static const Color softBlueBorder = Color(0xFFAEC3F4);

  /// App canvas neutral light background (`#F2F3F4`).
  static const Color canvasGray = Color(0xFFF2F3F4);

  /// Form field border light gray (`#DEE3EB`).
  static const Color fieldBorder = Color(0xFFDEE3EB);

  /// Primary charcoal body text (`#2F2F2E`).
  static const Color textPrimary = Color(0xFF2F2F2E);

  /// Secondary slate muted text (`#626B7B`).
  static const Color textSecondary = Color(0xFF626B7B);

  /// Light lavender-blue text on dark navy surfaces (`#D3DCF2`).
  static const Color onNavyMuted = Color(0xFFD3DCF2);

  /// Brand tag accent on dark navy (`#A9BFFF`).
  static const Color onNavyTag = Color(0xFFA9BFFF);

  /// Inactive navigation label/icon gray (`#BCBDBD`).
  static const Color navInactive = Color(0xFFBCBDBD);

  /// Official IPN Guinda / Crimson danger title (`#9D2430` / `#AA2835`).
  static const Color ipnGuinda = Color(0xFF9D2430);

  /// Soft rose background for high-priority badges (`#FCE8EB`).
  static const Color highPriorityBg = Color(0xFFFCE8EB);

  /// Crimson alert color for global internet outage warnings & destructive actions.
  static const Color outageAlertRed = Color(0xFFAA2835);

  /// Emerald green text for closed tickets & free laboratories (`#166D31`).
  static const Color successGreen = Color(0xFF166D31);

  /// Soft mint background for closed/free badges (`#E6F4E9`).
  static const Color successBg = Color(0xFFE6F4E9);

  /// Warm amber text for occupied labs / warnings (`#765500`).
  static const Color warningAmber = Color(0xFF765500);

  /// Soft cream-amber background for occupied badges (`#FFF4CC`).
  static const Color warningBg = Color(0xFFFFF4CC);

  /// Light Material 3 theme matching Pocket UDI Figma screens.
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: escomBlue,
      primary: escomBlue,
      secondary: escomCyan,
      tertiary: ipnGuinda,
      surface: Colors.white,
      error: outageAlertRed,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvasGray,
      appBarTheme: const AppBarTheme(
        backgroundColor: canvasGray,
        foregroundColor: escomBlue,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(
          color: textSecondary,
          fontSize: 15.5,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontSize: 14.5,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: fieldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: escomCyan, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: outageAlertRed),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: escomCyan,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 54),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: escomCyan,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: escomBlue,
          side: const BorderSide(color: fieldBorder),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  /// Dark Material 3 theme preserving Pocket UDI navy/electric-blue identity.
  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: escomCyan,
      brightness: Brightness.dark,
      primary: const Color(0xFF60A5FA),
      secondary: const Color(0xFF93C5FD),
      tertiary: const Color(0xFFF43F5E),
      surface: const Color(0xFF111C44),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF070F2B),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF070F2B),
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: const Color(0xFF111C44),
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF111C44),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF24346B)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF24346B)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: escomCyan,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 54),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  /// Foreground text color for a [TicketStatus] badge in Pocket UDI style.
  static Color colorForStatus(TicketStatus status) {
    switch (status) {
      case TicketStatus.abierto:
      case TicketStatus.asignadoTrabajador:
      case TicketStatus.asignadoServicio:
      case TicketStatus.enProceso:
        return escomBlue;
      case TicketStatus.cerrado:
        return successGreen;
    }
  }

  /// Background pill color for a [TicketStatus] badge in Pocket UDI style.
  static Color backgroundForStatus(TicketStatus status) {
    switch (status) {
      case TicketStatus.abierto:
      case TicketStatus.asignadoTrabajador:
      case TicketStatus.asignadoServicio:
      case TicketStatus.enProceso:
        return softBlue;
      case TicketStatus.cerrado:
        return successBg;
    }
  }

  /// Short Pocket UDI status label matching Figma cards.
  static String shortStatusLabel(TicketStatus status) {
    switch (status) {
      case TicketStatus.abierto:
        return 'Abierto';
      case TicketStatus.asignadoTrabajador:
      case TicketStatus.asignadoServicio:
        return 'Asignado';
      case TicketStatus.enProceso:
        return 'En proceso';
      case TicketStatus.cerrado:
        return 'Cerrado';
    }
  }

  /// Returns the semantic accent color for a [UserRole].
  static Color colorForRole(UserRole role) {
    switch (role) {
      case UserRole.jefeUdi:
        return ipnGuinda;
      case UserRole.trabajadorUdi:
        return escomBlue;
      case UserRole.servicioSocial:
        return const Color(0xFF0D9488);
      case UserRole.alumno:
        return escomCyan;
    }
  }
}
