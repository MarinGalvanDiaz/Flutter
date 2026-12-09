import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';

/// Vista embebida del Speedtest institucional de ESCOM (`https://udi.escom.ipn.mx/speedtest`),
/// accesible exclusivamente para Jefe de la UDI, Trabajadores UDI y Servicio Social.
class EscomSpeedtestMenuView extends StatefulWidget {
  /// Crea una instancia de [EscomSpeedtestMenuView].
  const EscomSpeedtestMenuView({
    super.key,
    required this.currentUser,
    this.onBack,
  });

  final UserModel currentUser;
  final VoidCallback? onBack;

  @override
  State<EscomSpeedtestMenuView> createState() => _EscomSpeedtestMenuViewState();
}

class _EscomSpeedtestMenuViewState extends State<EscomSpeedtestMenuView> {
  WebViewController? _controller;
  int _progress = 0;
  String? _webErrorDescription;
  bool _webViewSupported = true;

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  // Inicializa el WebView en plataformas nativas; en Web o ante error de soporte habilita el aviso de respaldo.
  void _initializeWebView() {
    if (kIsWeb) {
      _webViewSupported = false;
      return;
    }
    try {
      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (progress) {
              if (mounted) {
                setState(() => _progress = progress);
              }
            },
            onPageStarted: (_) {
              if (mounted) {
                setState(() => _webErrorDescription = null);
              }
            },
            onWebResourceError: (error) {
              if (error.isForMainFrame ?? true) {
                if (mounted) {
                  setState(() => _webErrorDescription = error.description);
                }
              }
            },
          ),
        )
        ..loadRequest(Uri.parse(EscomCatalog.speedtestUrl));
      _controller = ctrl;
    } on Object {
      _webViewSupported = false;
    }
  }

  // Reinicia el progreso y error previo para recargar la URL del servidor Speedtest ESCOM.
  void _reloadSpeedtest() {
    setState(() {
      _webErrorDescription = null;
      _progress = 0;
    });
    _controller?.loadRequest(Uri.parse(EscomCatalog.speedtestUrl));
  }

  @override
  Widget build(BuildContext context) {
    // Restringe la herramienta de diagnóstico de red a personal operativo y servicio social.
    if (widget.currentUser.role == UserRole.alumno) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Esta herramienta de diagnóstico de red es exclusiva para personal y servicio social de la UDI ESCOM.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PocketScreenHeader(
            title: 'Speedtest ESCOM',
            subtitle: EscomCatalog.speedtestUrl,
            onBack: widget.onBack,
            trailing: IconButton(
              tooltip: 'Recargar Speedtest',
              onPressed: _reloadSpeedtest,
              icon: const Icon(
                Icons.refresh_rounded,
                color: EscomTheme.escomBlue,
              ),
            ),
          ),
          if (_progress > 0 && _progress < 100)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: _progress / 100.0,
                  minHeight: 4,
                  color: EscomTheme.escomCyan,
                ),
              ),
            ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: !_webViewSupported || _controller == null
                    ? _buildFallbackNotice(
                        'Vista embebida WebView lista para Android / iOS apuntando a ${EscomCatalog.speedtestUrl}.',
                      )
                    : Stack(
                        children: <Widget>[
                          WebViewWidget(controller: _controller!),
                          if (_webErrorDescription != null)
                            _buildFallbackNotice(
                              'No se pudo establecer enlace directo con ${EscomCatalog.speedtestUrl} ($_webErrorDescription).\n\nVerifica estar conectado a la red institucional de la ESCOM-IPN.',
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Construye la vista de respaldo cuando WebView no está soportado o falla la conexión al servidor interno.
  Widget _buildFallbackNotice(String message) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const PocketMascotImage(width: 76, height: 92),
          const SizedBox(height: 12),
          const Text(
            'Servidor Speedtest UDI ESCOM',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: EscomTheme.escomBlue,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: EscomTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: _reloadSpeedtest,
            child: const Text('Reintentar conexión'),
          ),
        ],
      ),
    );
  }
}
