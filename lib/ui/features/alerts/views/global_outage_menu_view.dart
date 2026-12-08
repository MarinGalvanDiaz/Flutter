import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Pocket UDI Global Incident screen matching Figma Frame `11 · Incidencia global`:
/// - Header `"Incidencia global"` + `"Informa a toda la comunidad ESCOM."`
/// - `"Solo jefatura UDI"` pill + UDI Mascot
/// - `"Título de la incidencia"`, `"Descripción"`, `"Área afectada"` fields
/// - `"Visible para todos los roles"` soft-blue callout
/// - `"Publicar incidencia"` / `"Desactivar incidencia"` primary CTA
class GlobalOutageMenuView extends StatefulWidget {
  /// Creates a [GlobalOutageMenuView].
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
