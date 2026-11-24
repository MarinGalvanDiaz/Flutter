import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ticket_model.dart';
import '../../../domain/models/user_model.dart';

/// Institutional color palette and Material 3 themes for ESCOM - IPN.
class EscomTheme {
  const EscomTheme._();

  /// Official ESCOM Deep Navy Blue.
  static const Color escomBlue = Color(0xFF0A3D62);

  /// Secondary Cyan accent for interactive highlights.
  static const Color escomCyan = Color(0xFF0284C7);

  /// Official IPN Guinda (Burgundy) accent.
  static const Color ipnGuinda = Color(0xFF6D1A36);

  /// Crimson alert color for global internet outage warnings.
  static const Color outageAlertRed = Color(0xFFDC2626);

  /// Emerald green for closed tickets with verified photo evidence.
  static const Color successGreen = Color(0xFF15803D);

  /// Amber orange for tickets in progress or offline queue.
  static const Color warningAmber = Color(0xFFD97706);

  /// Light Material 3 theme tailored for high contrast and mobile legibility.
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: escomBlue,
      primary: escomBlue,
      secondary: escomCyan,
      tertiary: ipnGuinda,
      surface: const Color(0xFFF8FAFC),
      error: outageAlertRed,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      appBarTheme: const AppBarTheme(
        backgroundColor: escomBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: escomBlue, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: escomBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  /// Dark Material 3 theme for comfortable low-light laboratory usage.
  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: escomCyan,
      brightness: Brightness.dark,
      primary: const Color(0xFF38BDF8),
      secondary: const Color(0xFF7DD3FC),
      tertiary: const Color(0xFFF43F5E),
      surface: const Color(0xFF1E293B),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF0F172A),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF334155)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0F172A),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF334155)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0284C7),
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  /// Returns the semantic badge color for a [TicketStatus].
  static Color colorForStatus(TicketStatus status) {
    switch (status) {
      case TicketStatus.abierto:
        return const Color(0xFF2563EB);
      case TicketStatus.asignadoTrabajador:
        return const Color(0xFF7C3AED);
      case TicketStatus.asignadoServicio:
      case TicketStatus.enProceso:
        return warningAmber;
      case TicketStatus.cerrado:
        return successGreen;
    }
  }

  /// Returns the semantic badge color for a [UserRole].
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
