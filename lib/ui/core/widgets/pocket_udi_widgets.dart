import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../theme/escom_theme.dart';

/// Descriptor de un destino de pestaña en la barra inferior flotante de Pocket UDI.
class PocketNavItem {
  const PocketNavItem({
    required this.id,
    required this.label,
    required this.activeAsset,
    required this.inactiveAsset,
    required this.fallbackIcon,
  });

  final String id;
  final String label;
  final String activeAsset;
  final String inactiveAsset;
  final IconData fallbackIcon;
}

/// Renderiza un ícono PNG descargado desde Figma con respaldo elegante usando Material Icons.
class PocketPngIcon extends StatelessWidget {
  const PocketPngIcon({
    super.key,
    required this.assetPath,
    required this.fallbackIcon,
    this.size = 24,
    this.color,
  });

  final String assetPath;
  final IconData fallbackIcon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: color,
      errorBuilder: (_, __, ___) => Icon(
        fallbackIcon,
        size: size,
        color: color ?? EscomTheme.escomBlue,
      ),
    );
  }
}

/// Ilustración oficial del robot mascota UDI ESCOM descargada desde Figma de Pocket UDI.
class PocketMascotImage extends StatelessWidget {
  const PocketMascotImage({
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
  });

  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    // Escala a 3x para pantallas de alta densidad evitando decodificar la imagen completa innecesariamente.
    final targetCacheWidth =
        width != null && width!.isFinite ? (width! * 3).round() : 750;
    return Image.asset(
      'assets/images/udi_mascot.png',
      width: width,
      height: height,
      cacheWidth: targetCacheWidth,
      fit: fit,
      errorBuilder: (_, __, ___) => Icon(
        Icons.smart_toy_outlined,
        size: (height ?? 72) * 0.65,
        color: Colors.white,
      ),
    );
  }
}

/// Encabezado superior de pantalla alineado con los diseños de Figma en Pocket UDI:
/// - Pantallas de inicio: `"Hola, <Nombre>"` + subtítulo de rol + acciones de notificación/menú.
/// - Subpantallas: botón de retroceso (`assets/icons/back.png`) + título + subtítulo.
class PocketScreenHeader extends StatelessWidget {
  const PocketScreenHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onBack,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : EscomTheme.escomBlue;
    final subtitleColor =
        isDark ? EscomTheme.onNavyMuted : EscomTheme.textSecondary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (onBack != null) ...<Widget>[
                InkWell(
                  onTap: onBack,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12, top: 4, bottom: 4),
                    child: PocketPngIcon(
                      assetPath: 'assets/icons/back.png',
                      fallbackIcon: Icons.arrow_back_ios_new_rounded,
                      size: 24,
                      color: isDark ? Colors.white : null,
                    ),
                  ),
                ),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 26,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 15,
              height: 1.33,
              color: subtitleColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta destacada redondeada en azul marino profundo (`#09184D`) con título, subtítulo y mascota UDI.
class PocketHeroBannerCard extends StatelessWidget {
  const PocketHeroBannerCard({
    super.key,
    required this.headline,
    required this.subtitle,
    this.height = 228,
  });

  final String headline;
  final String subtitle;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: height),
      decoration: BoxDecoration(
        color: EscomTheme.escomBlue,
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.hardEdge,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 8, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    headline,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: EscomTheme.onNavyMuted,
                      fontSize: 15.5,
                      height: 1.32,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 176,
            height: height - 8,
            child: const PocketMascotImage(
              width: 176,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mosaico blanco con esquinas redondeadas de `14px` para métricas (`02` / `Abiertos`) de los resúmenes de Pocket UDI.
class PocketMetricTile extends StatelessWidget {
  const PocketMetricTile({
    super.key,
    required this.valueText,
    required this.label,
    this.onTap,
  });

  final String valueText;
  final String label;
  final VoidCallback? onTap;

  /// Formatea conteos enteros con cero a la izquierda (`02`, `08`, `12`) tal como en Figma.
  static String formatCount(int count) => count.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF111C44) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                valueText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 25,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : EscomTheme.escomBlue,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark
                      ? EscomTheme.onNavyMuted
                      : EscomTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mosaico de acceso rápido en cuadrícula 2x2 (`Accesos rápidos`) para las pantallas de inicio de Jefe y Trabajador.
class PocketQuickAccessTile extends StatelessWidget {
  const PocketQuickAccessTile({
    super.key,
    required this.label,
    required this.iconAsset,
    required this.fallbackIcon,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final String iconAsset;
  final IconData fallbackIcon;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = highlighted
        ? (isDark ? EscomTheme.navSelectedNavy : EscomTheme.softBlue)
        : (isDark ? const Color(0xFF111C44) : Colors.white);
    final fg = isDark ? Colors.white : EscomTheme.escomBlue;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 82,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              PocketPngIcon(
                assetPath: iconAsset,
                fallbackIcon: fallbackIcon,
                size: 24,
                color: isDark ? Colors.white : null,
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Píldora compacta redondeada (`rounded-[8px]`) para mostrar estado o prioridad.
class PocketPillBadge extends StatelessWidget {
  const PocketPillBadge({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.borderColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 13,
          height: 1.25,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Botón de filtro tipo píldora (`Todos`, `Abiertos`, `En proceso`, `Libres`, `Ocupados`)
/// acorde a las pantallas `03 · Mis tickets` y `14 · Laboratorios` de Figma.
class PocketFilterPill extends StatelessWidget {
  const PocketFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.unselectedSoftBlue = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool unselectedSoftBlue;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? (isDark ? EscomTheme.escomCyan : EscomTheme.escomBlue)
        : (isDark
            ? const Color(0xFF111C44)
            : (unselectedSoftBlue ? EscomTheme.softBlue : Colors.white));
    final fg = selected
        ? Colors.white
        : (isDark ? EscomTheme.onNavyMuted : EscomTheme.escomBlue);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón de acción secundaria en azul suave (`#E7EEFF`) de `54px` de alto (`rounded-[14px]`)
/// con texto en negrita `#09184D`, usado en acciones como `Ver mis horas`, `Cerrar sesión` o `Volver a mis tickets`.
class PocketSoftBlueButton extends StatelessWidget {
  const PocketSoftBlueButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: Material(
        color: EscomTheme.softBlue,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 19, color: EscomTheme.escomBlue),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: EscomTheme.escomBlue,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Caja azul suave con borde punteado para adjuntar evidencia fotográfica, alineada a `05 · Crear ticket` y `06 · Cerrar ticket` en Figma.
class PocketDashedPhotoBox extends StatelessWidget {
  const PocketDashedPhotoBox({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTapCamera,
    required this.onTapGallery,
    this.hasError = false,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTapCamera;
  final VoidCallback onTapGallery;
  final bool hasError;

  /// Muestra una hoja modal inferior para elegir entre tomar foto con cámara o seleccionar desde galería.
  Future<void> _showSourceSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Adjuntar evidencia fotográfica',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: EscomTheme.escomBlue,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Selecciona de dónde obtener la imagen (JPG o PNG):',
                  style: TextStyle(
                    fontSize: 14,
                    color: EscomTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onTapCamera();
                  },
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Tomar foto con la cámara'),
                ),
                const SizedBox(height: 10),
                PocketSoftBlueButton(
                  label: 'Elegir de la galería',
                  icon: Icons.photo_library_outlined,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onTapGallery();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final strokeColor =
        hasError ? EscomTheme.outageAlertRed : EscomTheme.softBlueBorder;

    return CustomPaint(
      foregroundPainter: _DashedRRectPainter(
        color: strokeColor,
        radius: 14,
      ),
      child: Material(
        color: hasError ? EscomTheme.highPriorityBg : EscomTheme.softBlue,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => _showSourceSheet(context),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: <Widget>[
                const PocketPngIcon(
                  assetPath: 'assets/icons/camera.png',
                  fallbackIcon: Icons.photo_camera_outlined,
                  size: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: hasError
                              ? EscomTheme.outageAlertRed
                              : EscomTheme.escomBlue,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          color: EscomTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Cámara',
                      onPressed: onTapCamera,
                      icon: const Icon(
                        Icons.camera_alt_outlined,
                        color: EscomTheme.escomBlue,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Galería',
                      onPressed: onTapGallery,
                      icon: const Icon(
                        Icons.photo_library_outlined,
                        color: EscomTheme.escomBlue,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pintor personalizado que dibuja un rectángulo con esquinas redondeadas y trazo discontinuo.
class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashWidth = 6.0;
    const dashSpace = 4.5;

    // Recorre cada métrica del contorno para extraer segmentos alternados de trazo y espacio.
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = math.min(distance + dashWidth, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

/// Barra de navegación inferior flotante tipo píldora (`Tab bar · centrado`) de Pocket UDI en Figma:
/// contenedor exterior `#09184D` (`rounded-[24px]`, `height: 74`) con píldora de selección activa
/// `#203574` (`rounded-[16px]`, `height: 54`), íconos/etiquetas activos en blanco e inactivos en `#BCBDBD`.
class PocketFloatingNavBar extends StatelessWidget {
  const PocketFloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelectIndex,
  });

  final List<PocketNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: isDark ? const Color(0xFF070F2B) : EscomTheme.canvasGray,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                height: 74,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: EscomTheme.escomBlue,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: EscomTheme.escomBlue.withValues(alpha: 0.18),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: List<Widget>.generate(items.length, (idx) {
                    final item = items[idx];
                    final isSelected = idx == selectedIndex;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelectIndex(idx),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          height: 54,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? EscomTheme.navSelectedNavy
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              PocketPngIcon(
                                assetPath: isSelected
                                    ? item.activeAsset
                                    : item.inactiveAsset,
                                fallbackIcon: item.fallbackIcon,
                                size: 22,
                                color: isSelected
                                    ? Colors.white
                                    : EscomTheme.navInactive,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.2,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: isSelected
                                      ? Colors.white
                                      : EscomTheme.navInactive,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
