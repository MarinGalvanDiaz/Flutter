import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';

/// Dedicated diagnostic menu embedding the official ESCOM Speedtest
/// (`https://udi.escom.ipn.mx/speedtest`) inside an embedded WebView ("iframe").
///
/// Accessible to Jefe de la UDI, Trabajadores de la UDI, and Alumnos de
/// Servicio Social (strictly excluded for regular ESCOM students).
class EscomSpeedtestMenuView extends StatefulWidget {
  /// Creates an [EscomSpeedtestMenuView].
  const EscomSpeedtestMenuView({
    super.key,
    required this.currentUser,
  });

  final UserModel currentUser;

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

  void _reloadSpeedtest() {
    setState(() {
      _webErrorDescription = null;
      _progress = 0;
    });
    _controller?.loadRequest(Uri.parse(EscomCatalog.speedtestUrl));
  }

  @override
  Widget build(BuildContext context) {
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
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Header Toolbar ("iframe" address & reload controls)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: EscomTheme.escomBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.speed_rounded,
                      color: EscomTheme.escomBlue,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Diagnóstico de Red • Speedtest ESCOM',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          EscomCatalog.speedtestUrl,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Recargar Speedtest ESCOM',
                    onPressed: _reloadSpeedtest,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
          ),
          if (_progress > 0 && _progress < 100)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: _progress / 100.0,
                  minHeight: 4,
                  color: EscomTheme.escomCyan,
                ),
              ),
            ),
          const SizedBox(height: 10),

          // Embedded WebView ("iframe" container)
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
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
                              'No se pudo establecer enlace directo con ${EscomCatalog.speedtestUrl} ($_webErrorDescription).\n\nVerifica estar conectado a la red institucional de la ESCOM-IPN y presiona Recargar.',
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

  Widget _buildFallbackNotice(String message) {
    return Container(
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.router_outlined,
            size: 48,
            color: EscomTheme.escomBlue,
          ),
          const SizedBox(height: 12),
          const Text(
            'Servidor Speedtest UDI ESCOM',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _reloadSpeedtest,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar Conexión'),
          ),
        ],
      ),
    );
  }
}
