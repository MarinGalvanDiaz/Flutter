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

/// Single source of truth for UDI ESCOM tickets, SQLite offline persistence,
/// automatic background synchronization, Mailtrap notifications, and the
/// Global Internet Outage Alert banner.
class TicketRepository {
  /// Creates a [TicketRepository].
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

  /// Returns the history of Mailtrap emails sent during the session.
  List<MailtrapDispatchSummary> get mailtrapLogs => apiClient.mailtrapLogs;

  /// Fetches the current Global Internet Outage Alert state.
  Future<SystemAlertModel> getSystemAlert() async {
    return apiClient.fetchSystemAlert();
  }

  /// Toggles the Global Internet Outage Alert (`jefe_udi` action).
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

  /// Fetches tickets for [currentUser], merging any unsynced offline reports
  /// stored in local SQLite (`pending_reports`) and updating the local cache.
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

  /// Returns all pending offline reports stored in local SQLite.
  Future<List<PendingReportModel>> getPendingOfflineReports() {
    return localDatabase.getPendingOfflineReports();
  }

  /// Creates a new report (`mal_funcionamiento` or `perdida_correo`).
  ///
  /// - If **online**: Uploads directly to PostgreSQL and sends Mailtrap receipt
  ///   emails to the reporting Student and the Jefe de la UDI.
  /// - If **offline**: Saves locally in SQLite (`pending_reports`) so it is
  ///   automatically uploaded as soon as internet connectivity is restored.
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

  /// Uploads all locally stored SQLite offline reports to the PostgreSQL server
  /// once internet connectivity returns, and triggers Mailtrap notifications.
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

  /// Updates an existing ticket's details (RF2 CRUD Update).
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

  /// Deletes a ticket and removes it from local SQLite cache (RF2 CRUD Delete).
  Future<void> deleteTicket(String ticketId) async {
    await apiClient.deleteTicket(ticketId);
    await localDatabase.removeCachedTicket(ticketId);
    await localDatabase.removePendingOfflineReport(ticketId);
  }

  /// Polls relevant email-backed notifications for [currentUser] and dispatches
  /// native local push notifications for unseen items (excluding email verification
  /// and password reset codes).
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

      // On first login on a device, skip showing old historical notifications
      // older than 2 minutes, while still pushing fresh/live ones.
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

  /// Lists active UDI workers with their current active ticket counts.
  Future<List<UserModel>> getWorkers() => apiClient.fetchWorkers();

  /// Lists `trabajador_udi` accounts that verified their email and await Jefe approval.
  Future<List<UserModel>> getPendingWorkers() => apiClient.fetchPendingWorkers();

  /// Approves a verified `trabajador_udi` account (`jefe_udi` action).
  Future<UserModel> approveWorker(String userId) =>
      apiClient.approveWorker(userId);

  /// Rejects and deletes an unapproved `trabajador_udi` request (`jefe_udi` action).
  Future<void> rejectWorker(String userId) => apiClient.rejectWorker(userId);

  /// Lists active Social Service students with their current active ticket counts.
  Future<List<UserModel>> getSocialServiceStudents() =>
      apiClient.fetchSocialServiceStudents();

  /// Manually assigns a ticket to a specific UDI worker (`jefe_udi`).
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

  /// Automatically assigns a ticket to the UDI worker with the lowest active
  /// workload (`jefe_udi` button "Mandar a elemento").
  Future<TicketModel> autoAssignTicketToWorker(String ticketId) async {
    final updated = await apiClient.autoAssignTicket(ticketId);
    await localDatabase.cacheTickets(<TicketModel>[updated]);
    return updated;
  }

  /// Automatically distributes all unassigned open tickets across UDI workers
  /// balanced by lowest active workload (`jefe_udi` button "Mandar pendientes a elementos").
  Future<List<TicketModel>> autoAssignAllPendingTickets() async {
    final assigned = await apiClient.autoAssignAllPendingTickets();
    await localDatabase.cacheTickets(assigned);
    return assigned;
  }

  /// Assigns a ticket to a Social Service student (`trabajador_udi` or `jefe_udi`).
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

  /// Closes a ticket with a mandatory photo of the finished work, sending
  /// Mailtrap emails to:
  /// 1. The person who closed the report (`closer.email`)
  /// 2. The Jefe de la UDI
  /// 3. The Student who originally reported it (`ticket.createdByEmail`)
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

  /// Checks whether an active report already exists for [laboratory] + [equipmentCode].
  Future<TicketModel?> checkActiveDuplicateTicket({
    required String laboratory,
    required String equipmentCode,
  }) =>
      apiClient.checkActiveDuplicateTicket(
        laboratory: laboratory,
        equipmentCode: equipmentCode,
      );

  /// Lists all students (`alumno` and `servicio_social`) with optional name search.
  Future<List<UserModel>> getStudentsAndSocialService({String? searchQuery}) =>
      apiClient.fetchStudentsAndSocialService(searchQuery: searchQuery);

  /// Changes a user's role between `alumno` and `servicio_social` (`jefe_udi` action).
  Future<UserModel> changeUserRole({
    required String targetUserId,
    required UserRole newRole,
  }) =>
      apiClient.changeUserRole(targetUserId: targetUserId, newRole: newRole);

  /// Selects or changes which single UDI worker can register social service hours (`jefe_udi`).
  Future<SystemAlertModel> setDesignatedHoursWorker({
    required UserModel worker,
    required String updatedByUserId,
  }) =>
      apiClient.setDesignatedHoursWorker(
        worker: worker,
        updatedByUserId: updatedByUserId,
      );

  /// Requests help from other UDI personnel on a ticket (`servicio_social` action).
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

  /// Fetches social service hours and the student summary table.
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

  /// Registers social service hours from [checkIn] and [checkOut] timestamps.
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

  /// Updates an existing social service hour record (`checkIn` & `checkOut`).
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

  /// Deletes a social service hour record.
  Future<void> deleteSocialServiceHours({
    required String recordId,
    required UserModel actor,
  }) =>
      apiClient.deleteSocialServiceHours(recordId: recordId, actor: actor);

  /// Lists dichotomous occupancy (12 labs x 9 ESCOM hour slots) for [recordDate] (`YYYY-MM-DD`).
  Future<List<LaboratorySlotOccupancyModel>> getLaboratoryOccupancyForDate(
    String recordDate,
  ) =>
      apiClient.fetchLaboratoryOccupancyForDate(recordDate);

  /// Sets dichotomous occupancy (`isOccupied`) for an ESCOM laboratory and hour slot.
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
