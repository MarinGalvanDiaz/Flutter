import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import '../config/env_config.dart';
import '../models/backend_models.dart';

/// Callback to persist email delivery logs in the database.
typedef EmailLogCallback = Future<void> Function({
  required String eventType,
  required List<String> recipients,
  required String subject,
  required String deliveryStatus,
  String? ticketId,
  String? errorMessage,
});

/// Service that sends transactional emails via Mailtrap (SMTP and HTTP API).
///
/// Implements the two core notification rules required by UDI ESCOM:
/// 1. **Report Created**: Sends receipt confirmation to the reporting **Student**
///    AND to the **Jefe de la UDI**.
/// 2. **Report Closed**: Sends closure notification to **3 recipients**:
///    - The **person who closed the report** (Trabajador UDI, Servicio Social, or Jefe)
///    - The **Jefe de la UDI**
///    - The **Student** who reported the issue.
class MailtrapService {
  /// Creates a [MailtrapService] configured via [EnvConfig].
  MailtrapService({
    required this.config,
    this.onEmailLogged,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  final EnvConfig config;
  final EmailLogCallback? onEmailLogged;
  final http.Client _httpClient;

  /// Sends acknowledgement emails when a student creates a report.
  ///
  /// Recipients:
  /// 1. Student who created the report (`ticket.createdByEmail`)
  /// 2. Jefe de la UDI (`jefeEmail`)
  Future<List<String>> sendReportCreatedEmails({
    required TicketRecord ticket,
    String? jefeEmailOverride,
  }) async {
    final jefeEmail = (jefeEmailOverride != null &&
            jefeEmailOverride.trim().isNotEmpty)
        ? jefeEmailOverride.trim()
        : config.jefeUdiEmail;

    final recipients = <String>{
      ticket.createdByEmail.trim(),
      jefeEmail,
    }.where((e) => e.isNotEmpty).toList();

    final typeLabel = ticket.type == TicketTypes.malFuncionamiento
        ? 'Mal Funcionamiento de Equipo'
        : 'Solicitud / Pérdida de Correo Institucional';

    final subject =
        '[UDI ESCOM] Acuse de Recibido - Ticket ${ticket.folio} ($typeLabel)';

    final htmlBody = '''
<!DOCTYPE html>
<html lang="es">
<head><meta charset="UTF-8"></head>
<body style="font-family: Arial, sans-serif; color: #1e293b; background: #f8fafc; padding: 20px;">
  <div style="max-width: 600px; margin: 0 auto; background: #ffffff; border-radius: 12px; border: 1px solid #e2e8f0; overflow: hidden;">
    <div style="background: #003366; color: #ffffff; padding: 20px;">
      <h2 style="margin: 0;">Unidad de Informática - ESCOM IPN</h2>
      <p style="margin: 4px 0 0; opacity: 0.9;">Acuse de Recibido de Reporte de Incidencia</p>
    </div>
    <div style="padding: 24px;">
      <p>Se ha registrado exitosamente un nuevo reporte en el Sistema de Incidencias de la UDI ESCOM:</p>
      <table style="width: 100%; border-collapse: collapse; margin: 16px 0;">
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Folio:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${ticket.folio}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Tipo:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">$typeLabel</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Alumno Reportante:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${ticket.createdByName} (Boleta: ${ticket.createdByBoleta})</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Correo del Alumno:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${ticket.createdByEmail}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Título / Detalle:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${ticket.title} - ${ticket.description}</td></tr>
      </table>
      <p style="font-size: 13px; color: #64748b;">Notificación enviada automáticamente al Alumno reportante y al Jefe de la UDI vía Mailtrap.</p>
    </div>
  </div>
</body>
</html>
''';

    await _dispatchEmail(
      eventType: 'REPORT_CREATED',
      ticketId: ticket.id,
      recipients: recipients,
      subject: subject,
      htmlBody: htmlBody,
    );

    return recipients;
  }

  /// Sends notification emails when a ticket is closed by a UDI worker,
  /// social service student, or UDI chief.
  ///
  /// Recipients:
  /// 1. The person who closed the report (`closerEmail`)
  /// 2. The Jefe de la UDI (`jefeEmail`)
  /// 3. The Student who originally reported it (`ticket.createdByEmail`)
  Future<List<String>> sendReportClosedEmails({
    required TicketRecord ticket,
    required String closerName,
    required String closerEmail,
    String? jefeEmailOverride,
  }) async {
    final jefeEmail = (jefeEmailOverride != null &&
            jefeEmailOverride.trim().isNotEmpty)
        ? jefeEmailOverride.trim()
        : config.jefeUdiEmail;

    final recipients = <String>{
      closerEmail.trim(),
      jefeEmail,
      ticket.createdByEmail.trim(),
    }.where((e) => e.isNotEmpty).toList();

    final subject =
        '[UDI ESCOM] Reporte Cerrado con Evidencia - Ticket ${ticket.folio}';

    final htmlBody = '''
<!DOCTYPE html>
<html lang="es">
<head><meta charset="UTF-8"></head>
<body style="font-family: Arial, sans-serif; color: #1e293b; background: #f8fafc; padding: 20px;">
  <div style="max-width: 600px; margin: 0 auto; background: #ffffff; border-radius: 12px; border: 1px solid #e2e8f0; overflow: hidden;">
    <div style="background: #166534; color: #ffffff; padding: 20px;">
      <h2 style="margin: 0;">Unidad de Informática - ESCOM IPN</h2>
      <p style="margin: 4px 0 0; opacity: 0.9;">Notificación de Cierre de Reporte</p>
    </div>
    <div style="padding: 24px;">
      <p>El reporte con folio <strong>${ticket.folio}</strong> ha sido atendido y cerrado con evidencia fotográfica del trabajo terminado:</p>
      <table style="width: 100%; border-collapse: collapse; margin: 16px 0;">
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Folio:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${ticket.folio}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Cerrado por:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">$closerName ($closerEmail)</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Alumno Reportante:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${ticket.createdByName} (${ticket.createdByEmail})</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Notas de Cierre:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${ticket.resolutionNotes ?? 'Trabajo concluido satisfactoriamente con evidencia fotográfica.'}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Evidencia Fotográfica:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">Adjunta en el expediente del ticket</td></tr>
      </table>
      <p style="font-size: 13px; color: #64748b;">Notificación enviada a la persona que cerró el reporte, al Jefe de la UDI y al Alumno reportante vía Mailtrap.</p>
    </div>
  </div>
</body>
</html>
''';

    await _dispatchEmail(
      eventType: 'REPORT_CLOSED',
      ticketId: ticket.id,
      recipients: recipients,
      subject: subject,
      htmlBody: htmlBody,
    );

    return recipients;
  }

  /// Sends a password recovery verification code via Mailtrap (RF1).
  Future<void> sendPasswordResetEmail({
    required String email,
    required String fullName,
    required String resetCode,
  }) async {
    final subject = '[UDI ESCOM] Código de Recuperación de Contraseña';
    final htmlBody = '''
<div style="font-family: Arial, sans-serif; padding: 20px;">
  <h2>Recuperación de Contraseña - UDI ESCOM</h2>
  <p>Hola <strong>$fullName</strong>,</p>
  <p>Tu código temporal de recuperación es: <strong style="font-size: 20px; color: #003366;">$resetCode</strong></p>
  <p>Este código expira en 15 minutos.</p>
</div>
''';

    await _dispatchEmail(
      eventType: 'PASSWORD_RESET',
      recipients: <String>[email],
      subject: subject,
      htmlBody: htmlBody,
    );
  }

  /// Sends a 6-digit registration email verification code via Mailtrap.
  Future<void> sendRegistrationVerificationEmail({
    required String email,
    required String fullName,
    required String verificationCode,
    required String role,
  }) async {
    final isWorker = role == UserRoles.trabajadorUdi;
    final roleNote = isWorker
        ? '<p style="font-size: 13px; color: #334155;">Una vez verificado tu correo, tu solicitud como <strong>Trabajador de la UDI</strong> será enviada al Jefe de la UDI para su aprobación final.</p>'
        : '<p style="font-size: 13px; color: #334155;">Ingresa este código en la aplicación para activar tu cuenta de inmediato.</p>';

    const subject = '[UDI ESCOM] Código de Verificación de Registro';
    final htmlBody = '''
<!DOCTYPE html>
<html lang="es">
<head><meta charset="UTF-8"></head>
<body style="font-family: Arial, sans-serif; color: #1e293b; background: #f8fafc; padding: 20px;">
  <div style="max-width: 560px; margin: 0 auto; background: #ffffff; border-radius: 12px; border: 1px solid #e2e8f0; overflow: hidden;">
    <div style="background: #09184D; color: #ffffff; padding: 20px;">
      <h2 style="margin: 0;">Pocket UDI · ESCOM IPN</h2>
      <p style="margin: 4px 0 0; opacity: 0.9;">Verificación de correo electrónico</p>
    </div>
    <div style="padding: 24px;">
      <p>Hola <strong>$fullName</strong>,</p>
      <p>Para completar tu registro en el Sistema de Gestión de Incidencias de la UDI ESCOM, ingresa el siguiente código de verificación:</p>
      <div style="margin: 20px 0; padding: 16px; background: #E7EEFF; border-radius: 10px; text-align: center;">
        <span style="font-size: 28px; font-weight: bold; letter-spacing: 6px; color: #09184D;">$verificationCode</span>
      </div>
      $roleNote
      <p style="font-size: 12px; color: #64748b;">Este código expira en 15 minutos.</p>
    </div>
  </div>
</body>
</html>
''';

    await _dispatchEmail(
      eventType: 'EMAIL_VERIFICATION',
      recipients: <String>[email.trim()],
      subject: subject,
      htmlBody: htmlBody,
    );
  }

  /// Notifies the Jefe de la UDI when a newly registered UDI worker verifies
  /// their email and awaits approval.
  Future<List<String>> sendWorkerApprovalRequestToJefeEmail({
    required UserRecord worker,
    String? jefeEmailOverride,
  }) async {
    final liveConfig = EnvConfig.load();
    final jefeEmail = (jefeEmailOverride != null &&
            jefeEmailOverride.trim().isNotEmpty)
        ? jefeEmailOverride.trim()
        : liveConfig.jefeUdiEmail;

    final recipients = <String>[jefeEmail];
    final subject =
        '[UDI ESCOM] Solicitud de Aprobación de Trabajador UDI - ${worker.fullName}';
    final htmlBody = '''
<!DOCTYPE html>
<html lang="es">
<head><meta charset="UTF-8"></head>
<body style="font-family: Arial, sans-serif; color: #1e293b; background: #f8fafc; padding: 20px;">
  <div style="max-width: 560px; margin: 0 auto; background: #ffffff; border-radius: 12px; border: 1px solid #e2e8f0; overflow: hidden;">
    <div style="background: #09184D; color: #ffffff; padding: 20px;">
      <h2 style="margin: 0;">Jefatura UDI · ESCOM IPN</h2>
      <p style="margin: 4px 0 0; opacity: 0.9;">Nuevo Trabajador UDI pendiente de aprobación</p>
    </div>
    <div style="padding: 24px;">
      <p>El siguiente trabajador ya verificó su correo electrónico y solicita autorización para acceder como <strong>Trabajador de la UDI</strong>:</p>
      <table style="width: 100%; border-collapse: collapse; margin: 16px 0;">
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Nombre:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${worker.fullName}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">No. Empleado:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${worker.identifier}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Correo verificado:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${worker.email}</td></tr>
      </table>
      <p style="font-size: 13px; color: #64748b;">Ingresa a la sección <strong>Usuarios y roles</strong> en Pocket UDI para aprobar o rechazar esta solicitud.</p>
    </div>
  </div>
</body>
</html>
''';

    await _dispatchEmail(
      eventType: 'WORKER_APPROVAL_REQUESTED',
      recipients: recipients,
      subject: subject,
      htmlBody: htmlBody,
    );
    return recipients;
  }

  /// Notifies a UDI worker via Mailtrap once the Jefe de la UDI approves their account.
  Future<List<String>> sendWorkerApprovedEmail({
    required UserRecord worker,
  }) async {
    final recipients = <String>[worker.email.trim()];
    const subject = '[UDI ESCOM] Cuenta de Trabajador UDI Aprobada';
    final htmlBody = '''
<!DOCTYPE html>
<html lang="es">
<head><meta charset="UTF-8"></head>
<body style="font-family: Arial, sans-serif; color: #1e293b; background: #f8fafc; padding: 20px;">
  <div style="max-width: 560px; margin: 0 auto; background: #ffffff; border-radius: 12px; border: 1px solid #e2e8f0; overflow: hidden;">
    <div style="background: #166534; color: #ffffff; padding: 20px;">
      <h2 style="margin: 0;">Pocket UDI · ESCOM IPN</h2>
      <p style="margin: 4px 0 0; opacity: 0.9;">Acceso autorizado por Jefatura UDI</p>
    </div>
    <div style="padding: 24px;">
      <p>Hola <strong>${worker.fullName}</strong>,</p>
      <p>Tu cuenta como <strong>Trabajador de la UDI</strong> (${worker.identifier}) ha sido aprobada por el Jefe de la UDI. Ya puedes iniciar sesión en la aplicación.</p>
    </div>
  </div>
</body>
</html>
''';

    await _dispatchEmail(
      eventType: 'WORKER_APPROVED',
      recipients: recipients,
      subject: subject,
      htmlBody: htmlBody,
    );
    return recipients;
  }

  /// Sends an email notification via Mailtrap to both the Jefe de la UDI and the
  /// Social Service student when the student completes their 480 required hours.
  Future<List<String>> sendSocialServiceHoursCompletedEmails({
    required UserRecord student,
    required double totalHours,
    String? jefeEmailOverride,
  }) async {
    final liveConfig = EnvConfig.load();
    final jefeEmail = (jefeEmailOverride != null &&
            jefeEmailOverride.trim().isNotEmpty)
        ? jefeEmailOverride.trim()
        : liveConfig.jefeUdiEmail;

    final recipients = <String>{
      student.email.trim(),
      jefeEmail,
    }.where((e) => e.isNotEmpty).toList();

    final subject =
        '[UDI ESCOM] Servicio Social Concluido (${totalHours.toStringAsFixed(2)} hrs) - ${student.fullName}';

    final htmlBody = '''
<!DOCTYPE html>
<html lang="es">
<head><meta charset="UTF-8"></head>
<body style="font-family: Arial, sans-serif; color: #1e293b; background: #f8fafc; padding: 20px;">
  <div style="max-width: 600px; margin: 0 auto; background: #ffffff; border-radius: 12px; border: 1px solid #e2e8f0; overflow: hidden;">
    <div style="background: #0d9488; color: #ffffff; padding: 20px;">
      <h2 style="margin: 0;">Unidad de Informática - ESCOM IPN</h2>
      <p style="margin: 4px 0 0; opacity: 0.92;">Notificación de Término de Horas de Servicio Social</p>
    </div>
    <div style="padding: 24px;">
      <p>Se informa que el alumno de Servicio Social ha completado satisfactoriamente el total requerido de horas en la UDI ESCOM:</p>
      <table style="width: 100%; border-collapse: collapse; margin: 16px 0;">
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Alumno:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${student.fullName}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Boleta:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${student.identifier}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Correo Institucional:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;">${student.email}</td></tr>
        <tr><td style="padding: 8px; font-weight: bold; border-bottom: 1px solid #f1f5f9;">Total Acumulado:</td><td style="padding: 8px; border-bottom: 1px solid #f1f5f9;"><strong>${totalHours.toStringAsFixed(2)} / 480.00 horas</strong></td></tr>
      </table>
      <p style="font-size: 13px; color: #64748b;">Notificación enviada automáticamente al Jefe de la UDI y al Alumno de Servicio Social vía Mailtrap.</p>
    </div>
  </div>
</body>
</html>
''';

    await _dispatchEmail(
      eventType: 'SOCIAL_SERVICE_COMPLETED',
      recipients: recipients,
      subject: subject,
      htmlBody: htmlBody,
    );

    return recipients;
  }

  Future<void> _dispatchEmail({
    required String eventType,
    required List<String> recipients,
    required String subject,
    required String htmlBody,
    String? ticketId,
  }) async {
    var status = 'QUEUED';
    String? errorMessage;

    final liveConfig = EnvConfig.load();
    final smtpUser = liveConfig.mailtrapUser;
    final smtpPass = liveConfig.mailtrapPass;
    final apiToken = liveConfig.mailtrapApiToken;

    final hasRealSmtpCredentials = smtpUser.isNotEmpty &&
        smtpPass.isNotEmpty &&
        !smtpUser.contains('placeholder') &&
        !smtpPass.contains('placeholder');

    final hasRealApiToken =
        apiToken.isNotEmpty && !apiToken.contains('placeholder');

    try {
      if (hasRealApiToken) {
        await _sendViaMailtrapHttpApi(
          apiToken: apiToken,
          recipients: recipients,
          subject: subject,
          htmlBody: htmlBody,
        );
        status = 'SENT_MAILTRAP_API';
      } else if (hasRealSmtpCredentials) {
        await _sendViaMailtrapSmtp(
          host: liveConfig.mailtrapHost,
          port: liveConfig.mailtrapPort,
          username: smtpUser,
          password: smtpPass,
          recipients: recipients,
          subject: subject,
          htmlBody: htmlBody,
        );
        status = 'SENT_MAILTRAP_SMTP';
      } else {
        // Sandbox simulation log when placeholder credentials are in ../.env
        status = 'SANDBOX_LOGGED';
      }
    } on Object catch (e) {
      status = 'ERROR_FALLBACK_LOGGED';
      errorMessage = e.toString();
    }

    if (onEmailLogged != null) {
      await onEmailLogged!(
        eventType: eventType,
        ticketId: ticketId,
        recipients: recipients,
        subject: subject,
        deliveryStatus: status,
        errorMessage: errorMessage,
      );
    }
  }

  Future<void> _sendViaMailtrapHttpApi({
    required String apiToken,
    required List<String> recipients,
    required String subject,
    required String htmlBody,
  }) async {
    final uri = Uri.parse('https://send.api.mailtrap.io/api/send');
    final payload = <String, Object>{
      'from': <String, String>{
        'email': config.mailtrapFromEmail,
        'name': config.mailtrapFromName,
      },
      'to': recipients.map((email) => <String, String>{'email': email}).toList(),
      'subject': subject,
      'html': htmlBody,
    };

    final response = await _httpClient
        .post(
          uri,
          headers: <String, String>{
            'Authorization': 'Bearer $apiToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Mailtrap API respondió con estado ${response.statusCode}',
      );
    }
  }

  Future<void> _sendViaMailtrapSmtp({
    required String host,
    required int port,
    required String username,
    required String password,
    required List<String> recipients,
    required String subject,
    required String htmlBody,
  }) async {
    final socket =
        await Socket.connect(host, port, timeout: const Duration(seconds: 6));
    try {
      void writeLine(String cmd) {
        socket.add(utf8.encode('$cmd\r\n'));
      }

      await Future<void>.delayed(const Duration(milliseconds: 150));
      writeLine('EHLO escom.ipn.mx');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      writeLine('AUTH LOGIN');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      writeLine(base64.encode(utf8.encode(username)));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      writeLine(base64.encode(utf8.encode(password)));
      await Future<void>.delayed(const Duration(milliseconds: 150));

      writeLine('MAIL FROM:<${config.mailtrapFromEmail}>');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      for (final rcpt in recipients) {
        writeLine('RCPT TO:<$rcpt>');
        await Future<void>.delayed(const Duration(milliseconds: 80));
      }

      writeLine('DATA');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final headers = <String>[
        'From: "${config.mailtrapFromName}" <${config.mailtrapFromEmail}>',
        'To: ${recipients.join(", ")}',
        'Subject: $subject',
        'MIME-Version: 1.0',
        'Content-Type: text/html; charset=UTF-8',
        '',
        htmlBody,
        '.',
      ].join('\r\n');
      writeLine(headers);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      writeLine('QUIT');
      await socket.flush();
    } finally {
      await socket.close();
    }
  }
}
