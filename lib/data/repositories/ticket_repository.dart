import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/pending_report_model.dart';
import '../../domain/models/system_alert_model.dart';
import '../../domain/models/ticket_model.dart';
import '../../domain/models/udi_operations_models.dart';
import '../../domain/models/user_model.dart';
import '../services/api_client_service.dart';
import '../services/connectivity_sync_service.dart';
import '../services/local_database_service.dart';
import '../services/local_notification_service.dart';

/// Única fuente de verdad para los tickets de la UDI ESCOM, la persistencia offline en SQLite,
/// la sincronización automática en segundo plano, los avisos vía Mailtrap, el control
/// de horas de servicio social, la ocupación de laboratorios y la alerta global de red.
class TicketRepository {
  /// Crea una instancia de [TicketRepository] coordinando [apiClient], [localDatabase],
  /// [connectivityService] y [notificationService].
  TicketRepository({
    required this.apiClient,
    required this.localDatabase,
    required this.connectivityService,
    required this.notificationService,
  });

  final ApiClientService apiClient;
  final LocalDatabaseService localDatabase;
  final ConnectivitySyncService connectivityService;
  final LocalNotificationService notificationService;

  /// Devuelve el historial de correos registrados en Mailtrap durante la sesión actual.
  List<MailtrapDispatchSummary> get mailtrapLogs => apiClient.mailtrapLogs;

  /// Consulta el estado actual de la alerta global de falla en el servicio de internet.
  Future<SystemAlertModel> getSystemAlert() async {
    return apiClient.fetchSystemAlert();
  }

  /// Activa o desactiva la alerta global de falla de internet (acción exclusiva de `jefe_udi`).
  /// Si [active] es `true`, dispara también una notificación local inmediata con [message].
  Future<SystemAlertModel> setInternetOutageAlert({
    required bool active,
    required String message,
    required UserModel actor,
  }) async {
    final updated = await apiClient.updateSystemAlert(
      internetOutageActive: active,
      outageMessage: message,
      updatedByUserId: actor.id,
    );

    if (active) {
      await notificationService.showNotification(
        title: 'Aviso Global UDI ESCOM: Falla en Internet',
        body: updated.outageMessage,
      );
    }

    return updated;
  }

  /// Obtiene los tickets visibles para [currentUser], combinando cualquier reporte
  /// pendiente de sincronizar almacenado en SQLite (`pending_reports`) y actualizando
  /// la caché local cuando hay conexión a internet.
  Future<List<TicketModel>> getTicketsForUser(UserModel currentUser) async {
    final pendingReports = await localDatabase.getPendingOfflineReports();
    final userPendingPreviews = pendingReports
        .where(
          (r) =>
              currentUser.role == UserRole.jefeUdi ||
              r.createdById == currentUser.id,
        )
        .map((r) => r.toPreviewTicket())
        .toList();

    if (connectivityService.isOnline) {
      final remoteTickets =
          await apiClient.fetchTickets(currentUser: currentUser);
      await localDatabase.cacheTickets(remoteTickets);
      return <TicketModel>[
        ...userPendingPreviews,
        ...remoteTickets,
      ];
    } else {
      final cached = await localDatabase.getCachedTickets();
      final filteredCache = cached.where((t) {
        switch (currentUser.role) {
          case UserRole.jefeUdi:
            return true;
          case UserRole.trabajadorUdi:
            return t.assignedWorkerId == currentUser.id;
          case UserRole.servicioSocial:
            return t.assignedSocialServiceId == currentUser.id;
          case UserRole.alumno:
            return t.createdById == currentUser.id;
        }
      }).toList();

      return <TicketModel>[
        ...userPendingPreviews,
        ...filteredCache,
      ];
    }
  }

  /// Devuelve todos los reportes pendientes de sincronización guardados en SQLite local.
  Future<List<PendingReportModel>> getPendingOfflineReports() {
    return localDatabase.getPendingOfflineReports();
  }

  /// Crea un nuevo reporte (`mal_funcionamiento` o `perdida_correo`) a nombre de [creator].
  ///
  /// - **Con conexión**: lo sube directamente a PostgreSQL y envía correos de acuse
  ///   vía Mailtrap al alumno reportante y al Jefe de la UDI.
  /// - **Sin conexión**: lo encola localmente en SQLite (`pending_reports`) para que
  ///   se sincronice automáticamente en cuanto regrese la conectividad a internet.
  Future<({TicketModel ticket, bool savedOffline, List<String> notifiedEmails})>
      createReport({
    required UserModel creator,
    required TicketType type,
    required String title,
    required String description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
  }) async {
    final resolvedTitle = type == TicketType.perdidaCorreo
        ? 'Solicitud de Correo Institucional (@alumno.ipn.mx)'
        : title.trim();
    final resolvedDescription = type == TicketType.perdidaCorreo
        ? 'Solicitud de recuperación/asignación de correo institucional para el alumno ${creator.fullName} (Boleta: ${creator.identifier}).'
        : description.trim();

    if (!connectivityService.isOnline) {
      final tempId = 'off_${DateTime.now().microsecondsSinceEpoch}';
      final pending = PendingReportModel(
        clientTempId: tempId,
        type: type,
        title: resolvedTitle,
        description: resolvedDescription,
        laboratory: type == TicketType.malFuncionamiento ? laboratory : null,
        equipmentCode:
            type == TicketType.malFuncionamiento ? equipmentCode : null,
        problemPhotoBase64: problemPhotoBase64,
        createdById: creator.id,
        createdByName: creator.fullName,
        createdByEmail: creator.email,
        createdByBoleta: creator.identifier,
        createdAt: DateTime.now(),
      );

      await localDatabase.enqueueOfflineReport(pending);
      await notificationService.showNotification(
        title: 'Reporte guardado sin conexión (SQLite)',
        body:
            'Tu reporte se guardó localmente y se subirá automáticamente en cuanto tengas internet.',
      );

      return (
        ticket: pending.toPreviewTicket(),
        savedOffline: true,
        notifiedEmails: const <String>[],
      );
    }

    final result = await apiClient.createTicket(
      creator: creator,
      type: type,
      title: resolvedTitle,
      description: resolvedDescription,
      laboratory: laboratory,
      equipmentCode: equipmentCode,
      problemPhotoBase64: problemPhotoBase64,
    );

    await localDatabase.cacheTickets(<TicketModel>[result.ticket]);
    await notificationService.showNotification(
      title: 'Reporte ${result.ticket.folio} Recibido',
      body:
          'Mailtrap envió acuse de recibido a ${result.notifiedEmails.join(" y ")}.',
    );

    return (
      ticket: result.ticket,
      savedOffline: false,
      notifiedEmails: result.notifiedEmails,
    );
  }

  /// Sube al servidor PostgreSQL todos los reportes almacenados en la cola offline de SQLite
  /// en cuanto regresa la conexión a internet, eliminándolos de la cola y notificando al usuario.
  /// Devuelve la cantidad de reportes sincronizados exitosamente para [currentUser].
  Future<int> syncPendingOfflineReports(UserModel currentUser) async {
    if (!connectivityService.isOnline) return 0;

    final pendingList = await localDatabase.getPendingOfflineReports();
    if (pendingList.isEmpty) return 0;

    var syncedCount = 0;
    for (final pending in pendingList) {
      final created = await apiClient.createTicket(
        creator: currentUser,
        type: pending.type,
        title: pending.title,
        description: pending.description,
        clientTempId: pending.clientTempId,
        laboratory: pending.laboratory,
        equipmentCode: pending.equipmentCode,
        problemPhotoBase64: pending.problemPhotoBase64,
        createdOffline: true,
      );
      await localDatabase.removePendingOfflineReport(pending.clientTempId);
      await localDatabase.cacheTickets(<TicketModel>[created.ticket]);
      syncedCount++;
    }

    if (syncedCount > 0) {
      await notificationService.showNotification(
        title: 'Sincronización Offline Completada',
        body:
            'Se subieron $syncedCount reporte(s) pendientes al servidor PostgreSQL y se enviaron correos vía Mailtrap.',
      );
    }

    return syncedCount;
  }

  /// Actualiza los detalles ([title], [description], [laboratory], [equipmentCode],
  /// [problemPhotoBase64]) de un ticket existente identificado por [ticketId] (RF2 CRUD Update)
  /// y refresca la caché local.
  Future<TicketModel> updateTicket({
    required String ticketId,
    required String title,
    required String description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
  }) async {
    final updated = await apiClient.updateTicket(
      ticketId: ticketId,
      title: title,
      description: description,
      laboratory: laboratory,
      equipmentCode: equipmentCode,
      problemPhotoBase64: problemPhotoBase64,
    );
    await localDatabase.cacheTickets(<TicketModel>[updated]);
    return updated;
  }

  /// Elimina un ticket por su [ticketId] en el servidor y lo remueve tanto de la caché
  /// de SQLite como de la cola de reportes pendientes (RF2 CRUD Delete).
  Future<void> deleteTicket(String ticketId) async {
    await apiClient.deleteTicket(ticketId);
    await localDatabase.removeCachedTicket(ticketId);
    await localDatabase.removePendingOfflineReport(ticketId);
  }

  /// Consulta las notificaciones relevantes respaldadas por correo para [currentUser] y emite
  /// notificaciones push locales para los elementos no vistos (excluyendo códigos de verificación
  /// y recuperación de contraseña). Devuelve la cantidad de avisos mostrados.
  Future<int> syncUserPushNotifications(UserModel currentUser) async {
    if (!connectivityService.isOnline) return 0;

    final notifications = await apiClient.fetchRelevantNotifications(
      userEmail: currentUser.email,
    );
    if (notifications.isEmpty) return 0;

    final prefs = await SharedPreferences.getInstance();
    final seenKey = 'udi_seen_notif_ids_${currentUser.id}';
    final baselineKey = 'udi_notif_baseline_${currentUser.id}';
    final seenIds = (prefs.getStringList(seenKey) ?? const <String>[]).toSet();
    final hasBaseline = prefs.getBool(baselineKey) ?? false;
    final cutoff = DateTime.now().toUtc().subtract(const Duration(minutes: 2));

    var pushedCount = 0;
    for (final notif in notifications.reversed) {
      if (seenIds.contains(notif.id)) continue;
      seenIds.add(notif.id);

      // En el primer inicio de sesión en el dispositivo, se omiten notificaciones
      // históricas con más de 2 minutos de antigüedad, mostrando solo las recientes o en vivo.
      if (!hasBaseline && notif.sentAt.toUtc().isBefore(cutoff)) {
        continue;
      }

      await notificationService.showNotification(
        title: notif.title,
        body: notif.body,
      );
      pushedCount++;
    }

    final trimmedSeen = seenIds.length > 100
        ? seenIds.skip(seenIds.length - 100).toList()
        : seenIds.toList();
    await prefs.setStringList(seenKey, trimmedSeen);
    await prefs.setBool(baselineKey, true);
    return pushedCount;
  }

  /// Lista los trabajadores activos de la UDI junto con su conteo actual de tickets asignados.
  Future<List<UserModel>> getWorkers() => apiClient.fetchWorkers();

  /// Lista las cuentas de `trabajador_udi` que ya verificaron su correo y esperan aprobación del Jefe.
  Future<List<UserModel>> getPendingWorkers() => apiClient.fetchPendingWorkers();

  /// Aprueba la cuenta de un `trabajador_udi` verificado identificado por [userId] (acción de `jefe_udi`).
  Future<UserModel> approveWorker(String userId) =>
      apiClient.approveWorker(userId);

  /// Rechaza y elimina la solicitud de un `trabajador_udi` no aprobado identificado por [userId] (acción de `jefe_udi`).
  Future<void> rejectWorker(String userId) => apiClient.rejectWorker(userId);

  /// Lista los alumnos de Servicio Social activos con su conteo actual de tickets asignados.
  Future<List<UserModel>> getSocialServiceStudents() =>
      apiClient.fetchSocialServiceStudents();

  /// Asigna manualmente el ticket [ticketId] a un trabajador específico [workerId] de la UDI (`jefe_udi`).
  Future<TicketModel> assignTicketToWorker({
    required String ticketId,
    required String workerId,
  }) async {
    final updated = await apiClient.assignTicketToWorker(
      ticketId: ticketId,
      workerId: workerId,
    );
    await localDatabase.cacheTickets(<TicketModel>[updated]);
    return updated;
  }

  /// Asigna automáticamente el ticket [ticketId] al trabajador de la UDI con menor carga
  /// activa de trabajo (botón "Mandar a elemento" de `jefe_udi`).
  Future<TicketModel> autoAssignTicketToWorker(String ticketId) async {
    final updated = await apiClient.autoAssignTicket(ticketId);
    await localDatabase.cacheTickets(<TicketModel>[updated]);
    return updated;
  }

  /// Distribuye automáticamente todos los tickets abiertos sin asignar entre los trabajadores
  /// de la UDI equilibrando por menor carga activa (botón "Mandar pendientes a elementos" de `jefe_udi`).
  Future<List<TicketModel>> autoAssignAllPendingTickets() async {
    final assigned = await apiClient.autoAssignAllPendingTickets();
    await localDatabase.cacheTickets(assigned);
    return assigned;
  }

  /// Asigna el ticket [ticketId] a un alumno de Servicio Social [socialServiceUserId]
  /// (acción permitida para `trabajador_udi` o `jefe_udi`).
  Future<TicketModel> assignTicketToSocialService({
    required String ticketId,
    required String socialServiceUserId,
  }) async {
    final updated = await apiClient.assignTicketToSocialService(
      ticketId: ticketId,
      socialServiceUserId: socialServiceUserId,
    );
    await localDatabase.cacheTickets(<TicketModel>[updated]);
    return updated;
  }

  /// Cierra el ticket [ticketId] exigiendo la fotografía obligatoria del trabajo terminado
  /// ([resolutionPhotoBase64]) y notas opcionales ([resolutionNotes]), enviando correos vía Mailtrap a:
  /// 1. Quien cerró el reporte ([closer.email])
  /// 2. El Jefe de la UDI
  /// 3. El alumno que levantó originalmente el reporte
  Future<({TicketModel ticket, List<String> notifiedEmails})> closeTicket({
    required String ticketId,
    required UserModel closer,
    required String resolutionPhotoBase64,
    String? resolutionNotes,
  }) async {
    final result = await apiClient.closeTicket(
      ticketId: ticketId,
      closer: closer,
      resolutionPhotoBase64: resolutionPhotoBase64,
      resolutionNotes: resolutionNotes,
    );
    await localDatabase.cacheTickets(<TicketModel>[result.ticket]);
    await notificationService.showNotification(
      title: 'Reporte ${result.ticket.folio} Cerrado',
      body:
          'Mailtrap envió confirmación de cierre a: ${result.notifiedEmails.join(", ")}.',
    );
    return result;
  }

  /// Verifica si ya existe un reporte activo (no cerrado) para la combinación [laboratory] + [equipmentCode].
  Future<TicketModel?> checkActiveDuplicateTicket({
    required String laboratory,
    required String equipmentCode,
  }) =>
      apiClient.checkActiveDuplicateTicket(
        laboratory: laboratory,
        equipmentCode: equipmentCode,
      );

  /// Lista todos los alumnos (`alumno` y `servicio_social`), con filtro opcional por [searchQuery].
  Future<List<UserModel>> getStudentsAndSocialService({String? searchQuery}) =>
      apiClient.fetchStudentsAndSocialService(searchQuery: searchQuery);

  /// Cambia el rol de un usuario [targetUserId] entre `alumno` y `servicio_social` (`newRole`, acción de `jefe_udi`).
  Future<UserModel> changeUserRole({
    required String targetUserId,
    required UserRole newRole,
  }) =>
      apiClient.changeUserRole(targetUserId: targetUserId, newRole: newRole);

  /// Selecciona o cambia el único trabajador de la UDI [worker] autorizado por [updatedByUserId]
  /// para registrar horas de servicio social (acción de `jefe_udi`).
  Future<SystemAlertModel> setDesignatedHoursWorker({
    required UserModel worker,
    required String updatedByUserId,
  }) =>
      apiClient.setDesignatedHoursWorker(
        worker: worker,
        updatedByUserId: updatedByUserId,
      );

  /// Envía una solicitud de apoyo técnico a otro personal de la UDI sobre el ticket [ticketId]
  /// por parte de [requester] con las observaciones [notes] (acción de `servicio_social`).
  Future<TicketModel> requestHelpOnTicket({
    required String ticketId,
    required UserModel requester,
    required String notes,
  }) async {
    final updated = await apiClient.requestHelpOnTicket(
      ticketId: ticketId,
      requester: requester,
      notes: notes,
    );
    await localDatabase.cacheTickets(<TicketModel>[updated]);
    await notificationService.showNotification(
      title: 'Solicitud de Ayuda UDI (${updated.folio})',
      body: '${requester.fullName} solicitó apoyo técnico: $notes',
    );
    return updated;
  }

  /// Obtiene el paquete de registros de horas de servicio social (opcionalmente filtrado por [studentId]),
  /// la tabla resumen de alumnos y el trabajador designado actualmente.
  Future<
      ({
        List<SocialServiceHourModel> hours,
        List<SocialServiceStudentSummaryModel> studentsSummary,
        String? designatedWorkerId,
        String? designatedWorkerName,
      })> getSocialServiceHoursBundle({
    String? studentId,
  }) =>
      apiClient.fetchSocialServiceHoursBundle(studentId: studentId);

  /// Registra horas de servicio social para [student] por parte de [recorder] a partir de
  /// las marcas [checkIn] y [checkOut] (y descripción opcional [activityDescription]),
  /// notificando localmente al completar el registro o alcanzar las 480 horas.
  Future<
      ({
        SocialServiceHourModel record,
        bool hoursCompleted,
        List<String> completionNotified,
      })> recordSocialServiceHours({
    required UserModel student,
    required UserModel recorder,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  }) async {
    final result = await apiClient.recordSocialServiceHours(
      student: student,
      recorder: recorder,
      checkIn: checkIn,
      checkOut: checkOut,
      activityDescription: activityDescription,
    );
    await notificationService.showNotification(
      title: result.completionNotified.isNotEmpty
          ? '¡480 Horas de Servicio Social Concluidas!'
          : 'Horas de Servicio Social Registradas',
      body: result.completionNotified.isNotEmpty
          ? '${student.fullName} completó sus 480 hrs. Mailtrap notificó a: ${result.completionNotified.join(" y ")}.'
          : 'Se registraron ${result.record.hours.toStringAsFixed(2)} hrs para ${student.fullName}.',
    );
    return result;
  }

  /// Actualiza un registro existente de horas de servicio social ([recordId]) recalculando
  /// la duración entre [checkIn] y [checkOut] por parte de [actor].
  Future<
      ({
        SocialServiceHourModel record,
        bool hoursCompleted,
        List<String> completionNotified,
      })> updateSocialServiceHours({
    required String recordId,
    required UserModel actor,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  }) =>
      apiClient.updateSocialServiceHours(
        recordId: recordId,
        actor: actor,
        checkIn: checkIn,
        checkOut: checkOut,
        activityDescription: activityDescription,
      );

  /// Elimina permanentemente un registro de horas de servicio social ([recordId]) por parte de [actor].
  Future<void> deleteSocialServiceHours({
    required String recordId,
    required UserModel actor,
  }) =>
      apiClient.deleteSocialServiceHours(recordId: recordId, actor: actor);

  /// Consulta la matriz de ocupación dicotómica (12 laboratorios x 9 bloques de Hora ESCOM)
  /// para la fecha [recordDate] en formato `YYYY-MM-DD`.
  Future<List<LaboratorySlotOccupancyModel>> getLaboratoryOccupancyForDate(
    String recordDate,
  ) =>
      apiClient.fetchLaboratoryOccupancyForDate(recordDate);

  /// Establece el estado de ocupación dicotómica ([isOccupied]) del laboratorio [labCode]
  /// en la fecha [recordDate] y bloque [hourSlot], registrando quién actualizó ([updatedByName]).
  Future<LaboratorySlotOccupancyModel> setLaboratorySlotOccupancy({
    required String labCode,
    required String recordDate,
    required String hourSlot,
    required bool isOccupied,
    required String updatedByName,
  }) =>
      apiClient.setLaboratorySlotOccupancy(
        labCode: labCode,
        recordDate: recordDate,
        hourSlot: hourSlot,
        isOccupied: isOccupied,
        updatedByName: updatedByName,
      );
}
