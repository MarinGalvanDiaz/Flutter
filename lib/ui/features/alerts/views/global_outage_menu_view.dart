import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Pantalla de gestión de incidencias globales en Pocket UDI (Frame `11 · Incidencia global`):
/// - Encabezado `"Incidencia global"` con indicador exclusivo para `"Solo jefatura UDI"` y mascota UDI
/// - Campos para `"Título de la incidencia"`, `"Descripción"` y `"Área afectada"`
/// - Tarjeta informativa de visibilidad para todos los roles y estado del aviso activo
/// - Botones para publicar, actualizar o desactivar el aviso en la pantalla de inicio
class GlobalOutageMenuView extends StatefulWidget {
  /// Crea una instancia de [GlobalOutageMenuView].
  const GlobalOutageMenuView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    this.onBack,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final VoidCallback? onBack;

  @override
  State<GlobalOutageMenuView> createState() => _GlobalOutageMenuViewState();
}

class _GlobalOutageMenuViewState extends State<GlobalOutageMenuView> {
  final TextEditingController _titleController = TextEditingController(
    text: 'Intermitencia en la red del campus',
  );
  late TextEditingController _messageController;
  final TextEditingController _areaController = TextEditingController(
    text: 'Todos los laboratorios',
  );

  @override
  void initState() {
    super.initState();
    // Inicializa la descripción con el mensaje de falla vigente si ya hay un aviso activo.
    _messageController = TextEditingController(
      text: widget.ticketsViewModel.systemAlert.outageMessage.isNotEmpty
          ? widget.ticketsViewModel.systemAlert.outageMessage
          : 'Estamos trabajando para restablecer la conexión. Evita duplicar reportes de red.',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _areaController.dispose();
    super.dispose();
  }

  // Construye la etiqueta tipográfica estándar sobre cada campo de entrada.
  Widget _fieldLabel(String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white : EscomTheme.textPrimary,
        ),
      ),
    );
  }

  // Compone el texto final de la alerta anteponiendo título y área afectada si no están ya contenidos en la descripción.
  String _composedAlertMessage() {
    final title = _titleController.text.trim();
    final desc = _messageController.text.trim();
    final area = _areaController.text.trim();
    if (desc.contains(title)) return desc;
    final parts = <String>[
      if (title.isNotEmpty) title,
      if (area.isNotEmpty) '($area)',
    ];
    final prefix = parts.join(' ');
    if (prefix.isEmpty) return desc;
    return '$prefix: $desc';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        final alert = widget.ticketsViewModel.systemAlert;

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          children: <Widget>[
            PocketScreenHeader(
              title: 'Incidencia global',
              subtitle: 'Informa a toda la comunidad ESCOM.',
              onBack: widget.onBack,
            ),

            Row(
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      const PocketPillBadge(
                        label: 'Solo jefatura UDI',
                        backgroundColor: EscomTheme.softBlue,
                        textColor: EscomTheme.escomBlue,
                      ),
                      if (alert.internetOutageActive)
                        const PocketPillBadge(
                          label: 'Aviso activo',
                          backgroundColor: EscomTheme.highPriorityBg,
                          textColor: EscomTheme.ipnGuinda,
                        ),
                    ],
                  ),
                ),
                const PocketMascotImage(width: 68, height: 86),
              ],
            ),
            const SizedBox(height: 16),

            _fieldLabel('Título de la incidencia'),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                hintText: 'Intermitencia en la red del campus',
              ),
            ),
            const SizedBox(height: 16),

            _fieldLabel('Descripción'),
            TextField(
              controller: _messageController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText:
                    'Estamos trabajando para restablecer la conexión. Evita duplicar reportes de red.',
              ),
            ),
            const SizedBox(height: 16),

            _fieldLabel('Área afectada'),
            TextField(
              controller: _areaController,
              decoration: const InputDecoration(
                hintText: 'Todos los laboratorios',
              ),
            ),
            const SizedBox(height: 20),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: alert.internetOutageActive
                    ? EscomTheme.highPriorityBg
                    : EscomTheme.softBlue,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    alert.internetOutageActive
                        ? 'Aviso global publicado actualmente'
                        : 'Visible para todos los roles',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: alert.internetOutageActive
                          ? EscomTheme.ipnGuinda
                          : EscomTheme.escomBlue,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    alert.internetOutageActive
                        ? alert.outageMessage
                        : 'Se mostrará como un aviso en Inicio.',
                    style: TextStyle(
                      fontSize: 15,
                      color: alert.internetOutageActive
                          ? EscomTheme.textPrimary
                          : EscomTheme.escomBlue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Si la incidencia está activa permite actualizar el texto o desactivarla; en caso contrario permite publicarla.
            if (alert.internetOutageActive) ...<Widget>[
              ElevatedButton(
                onPressed: () {
                  widget.ticketsViewModel.toggleGlobalInternetOutage(
                    jefeUser: widget.currentUser,
                    active: true,
                    customMessage: _composedAlertMessage(),
                  );
                },
                child: const Text('Actualizar aviso activo'),
              ),
              const SizedBox(height: 10),
              PocketSoftBlueButton(
                label: 'Desactivar incidencia global',
                onPressed: () {
                  widget.ticketsViewModel.toggleGlobalInternetOutage(
                    jefeUser: widget.currentUser,
                    active: false,
                    customMessage: _composedAlertMessage(),
                  );
                },
              ),
            ] else
              ElevatedButton(
                onPressed: () {
                  widget.ticketsViewModel.toggleGlobalInternetOutage(
                    jefeUser: widget.currentUser,
                    active: true,
                    customMessage: _composedAlertMessage(),
                  );
                },
                child: const Text('Publicar incidencia'),
              ),
          ],
        );
      },
    );
  }
}
