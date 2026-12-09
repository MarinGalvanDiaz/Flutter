import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ticket_model.dart';
import '../../../domain/models/user_model.dart';

/// Tokens de diseño oficiales de Pocket UDI (ESCOM - IPN) y temas de Material 3
/// alineados directamente con la especificación de Figma de Pocket UDI.
class EscomTheme {
  const EscomTheme._();

  /// Color de marca principal azul marino profundo (`#09184D`).
  static const Color escomBlue = Color(0xFF09184D);

  /// Azul marino para la píldora del elemento activo en la barra de navegación (`#203574`).
  static const Color navSelectedNavy = Color(0xFF203574);

  /// Azul eléctrico interactivo para llamadas a la acción principales (`#2563EB`).
  static const Color escomCyan = Color(0xFF2563EB);

  /// Tinte azul bígaro suave para superficies secundarias (`#E7EEFF`).
  static const Color softBlue = Color(0xFFE7EEFF);

  /// Azul suave para bordes punteados y acentos sutiles (`#AEC3F4`).
  static const Color softBlueBorder = Color(0xFFAEC3F4);

  /// Fondo gris claro neutro para el lienzo general de la aplicación (`#F2F3F4`).
  static const Color canvasGray = Color(0xFFF2F3F4);

  /// Gris claro para bordes de campos de formulario (`#DEE3EB`).
  static const Color fieldBorder = Color(0xFFDEE3EB);

  /// Color carbón principal para texto de cuerpo (`#2F2F2E`).
  static const Color textPrimary = Color(0xFF2F2F2E);

  /// Color pizarra atenuado para texto secundario (`#626B7B`).
  static const Color textSecondary = Color(0xFF626B7B);

  /// Texto azul lavanda claro sobre superficies azul marino oscuro (`#D3DCF2`).
  static const Color onNavyMuted = Color(0xFFD3DCF2);

  /// Acento de etiqueta de marca sobre fondo azul marino oscuro (`#A9BFFF`).
  static const Color onNavyTag = Color(0xFFA9BFFF);

  /// Gris para íconos y etiquetas inactivas en la barra de navegación (`#BCBDBD`).
  static const Color navInactive = Color(0xFFBCBDBD);

  /// Color oficial guinda/carmesí del IPN para títulos de alerta y peligro (`#9D2430` / `#AA2835`).
  static const Color ipnGuinda = Color(0xFF9D2430);

  /// Fondo rosa suave para insignias de prioridad alta (`#FCE8EB`).
  static const Color highPriorityBg = Color(0xFFFCE8EB);

  /// Rojo carmesí para avisos globales de falla de internet y acciones destructivas.
  static const Color outageAlertRed = Color(0xFFAA2835);

  /// Verde esmeralda para texto de tickets cerrados y laboratorios libres (`#166D31`).
  static const Color successGreen = Color(0xFF166D31);

  /// Fondo menta suave para insignias de cerrado o disponible (`#E6F4E9`).
  static const Color successBg = Color(0xFFE6F4E9);

  /// Ámbar cálido para texto de laboratorios ocupados y advertencias (`#765500`).
  static const Color warningAmber = Color(0xFF765500);

  /// Fondo crema ámbar suave para insignias de estado ocupado o pendiente (`#FFF4CC`).
  static const Color warningBg = Color(0xFFFFF4CC);

  /// Tema claro de Material 3 que replica las pantallas de Pocket UDI en Figma.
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

  /// Tema oscuro de Material 3 que conserva la identidad azul marino y azul eléctrico de Pocket UDI.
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

  /// Devuelve el color de texto para la insignia de un [TicketStatus] al estilo Pocket UDI.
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

  /// Devuelve el color de fondo de la píldora para la insignia de un [TicketStatus] al estilo Pocket UDI.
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

  /// Etiqueta corta del estado del ticket que coincide con las tarjetas de Figma en Pocket UDI.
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

  /// Devuelve el color de acento semántico asociado a un [UserRole].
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
