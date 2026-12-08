import 'package:flutter/foundation.dart';

import '../../../../data/repositories/ticket_repository.dart';
import '../../../../data/services/api_client_service.dart';
import '../../../../data/services/connectivity_sync_service.dart';
import '../../../../domain/models/pending_report_model.dart';
import '../../../../domain/models/system_alert_model.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';

/// MVVM ViewModel managing tickets CRUD, real-time search & filtering (RF2),
/// Jefe UDI auto-assign & global internet outage switch, Trabajador UDI
/// social service assignment, closure with mandatory photo, and SQLite
/// offline persistence + automatic background sync.
class TicketsViewModel extends ChangeNotifier {
  /// Creates a [TicketsViewModel].
  TicketsViewModel({
    required this.ticketRepository,
    required this.connectivityService,
  }) {
    connectivityService.addListener(_onConnectivityChanged);
    connectivityService.onInternetRestored = _handleAutomaticOfflineSync;
  }

  final TicketRepository ticketRepository;
  final ConnectivitySyncService connectivityService;

  UserModel? _activeUser;
  List<TicketModel> _allTickets = <TicketModel>[];
  List<PendingReportModel> _pendingOfflineReports = <PendingReportModel>[];
  List<UserModel> _workers = <UserModel>[];
  List<UserModel> _pendingWorkerApprovals = <UserModel>[];
  List<UserModel> _socialServiceStudents = <UserModel>[];
  List<UserModel> _allStudentAndSocialServiceUsers = <UserModel>[];
  List<SocialServiceHourModel> _socialServiceHours = <SocialServiceHourModel>[];
  List<SocialServiceStudentSummaryModel> _socialServiceSummary =
      <SocialServiceStudentSummaryModel>[];
  List<LaboratorySlotOccupancyModel> _labOccupancySlots =
      <LaboratorySlotOccupancyModel>[];
  String _selectedOccupancyDate = EscomCatalog.formatDate(DateTime.now());
  String _studentNameSearchQuery = '';
  SystemAlertModel _systemAlert = SystemAlertModel.initial();

  String _searchQuery = '';
  TicketStatus? _selectedStatusFilter;
  TicketType? _selectedTypeFilter;

  bool _isLoading = false;
  bool _isSyncingOffline = false;
  String? _lastFeedbackMessage;
  String? _errorMessage;

  /// All tickets loaded for the active user before client-side search/filter.
  List<TicketModel> get allTickets => _allTickets;

  /// Filtered and sorted tickets matching [_searchQuery], [_selectedStatusFilter],
  /// and [_selectedTypeFilter] in real time (RF2).
  List<TicketModel> get filteredTickets {
    final q = _searchQuery.trim().toLowerCase();
    return _allTickets.where((ticket) {
      if (_selectedStatusFilter != null &&
          ticket.status != _selectedStatusFilter) {
        return false;
      }
      if (_selectedTypeFilter != null && ticket.type != _selectedTypeFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchesFolio = ticket.folio.toLowerCase().contains(q);
        final matchesTitle = ticket.title.toLowerCase().contains(q);
        final matchesDesc = ticket.description.toLowerCase().contains(q);
        final matchesBoleta =
            ticket.createdByBoleta.toLowerCase().contains(q);
        final matchesCreator =
            ticket.createdByName.toLowerCase().contains(q);
        final matchesLab =
            ticket.laboratory?.toLowerCase().contains(q) ?? false;
        final matchesEquip =
            ticket.equipmentCode?.toLowerCase().contains(q) ?? false;
        return matchesFolio ||
            matchesTitle ||
            matchesDesc ||
            matchesBoleta ||
            matchesCreator ||
            matchesLab ||
            matchesEquip;
      }
      return true;
    }).toList();
  }

  /// Reports currently stored in local SQLite waiting for internet connection.
  List<PendingReportModel> get pendingOfflineReports => _pendingOfflineReports;

  /// Active UDI workers sorted by lowest active ticket count.
  List<UserModel> get workers => _workers;

  /// Verified `trabajador_udi` accounts awaiting approval by Jefe de la UDI.
  List<UserModel> get pendingWorkerApprovals => _pendingWorkerApprovals;

  /// Active Social Service students sorted by lowest active ticket count.
  List<UserModel> get socialServiceStudents => _socialServiceStudents;

  /// All registered `alumno` and `servicio_social` users filtered by [_studentNameSearchQuery].
  List<UserModel> get allStudentAndSocialServiceUsers {
    final q = _studentNameSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return _allStudentAndSocialServiceUsers;
    return _allStudentAndSocialServiceUsers.where((u) {
      return u.fullName.toLowerCase().contains(q) ||
          u.identifier.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();
  }

  /// Active Social Service students filtered by [_studentNameSearchQuery].
  List<UserModel> get filteredSocialServiceStudents {
    final q = _studentNameSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return _socialServiceStudents;
    return _socialServiceStudents.where((u) {
      return u.fullName.toLowerCase().contains(q) ||
          u.identifier.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();
  }

  /// Current search query used by Jefe UDI to filter students / social service by name.
  String get studentNameSearchQuery => _studentNameSearchQuery;

  /// Summary table rows for all Social Service students (filtered by [_studentNameSearchQuery]).
  List<SocialServiceStudentSummaryModel> get socialServiceSummary {
    final q = _studentNameSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return _socialServiceSummary;
    return _socialServiceSummary.where((s) {
      return s.fullName.toLowerCase().contains(q) ||
          s.identifier.toLowerCase().contains(q) ||
          s.email.toLowerCase().contains(q);
    }).toList();
  }

  /// Registered social service hours for the active student or all students.
  List<SocialServiceHourModel> get socialServiceHours => _socialServiceHours;

  /// Returns hours records belonging to [studentId].
  List<SocialServiceHourModel> hoursForStudent(String studentId) =>
      _socialServiceHours.where((h) => h.studentId == studentId).toList();

  /// Total accumulated hours in [_socialServiceHours].
  double get totalSocialServiceHours =>
      _socialServiceHours.fold<double>(0.0, (sum, item) => sum + item.hours);

  /// Whether [user] is authorized to view all social service hours and register/edit/delete them.
  /// Only `jefe_udi` and the single `trabajador_udi` designated by the Jefe are allowed.
  bool canUserManageSocialServiceHours(UserModel user) {
    if (user.role == UserRole.jefeUdi) return true;
    if (user.role == UserRole.trabajadorUdi) {
      return user.id == _systemAlert.designatedHoursWorkerId;
    }
    return false;
  }

  /// Currently selected date (`YYYY-MM-DD`) for the laboratory occupancy table.
  String get selectedOccupancyDate => _selectedOccupancyDate;

  /// Dichotomous occupancy slots (12 labs x 9 ESCOM hours) for [_selectedOccupancyDate].
  List<LaboratorySlotOccupancyModel> get labOccupancySlots =>
      _labOccupancySlots;

  /// Lookup helper for dichotomous occupancy of [labCode] and [hourSlot] on [_selectedOccupancyDate].
  bool isLabSlotOccupied(String labCode, String hourSlot) {
    for (final s in _labOccupancySlots) {
      if (s.labCode == labCode && s.hourSlot == hourSlot) {
        return s.isOccupied;
      }
    }
    return false;
  }

  /// Global Internet Outage Alert state controlled by `jefe_udi`.
  SystemAlertModel get systemAlert => _systemAlert;

  /// Current search query string.
  String get searchQuery => _searchQuery;

  /// Selected status filter, or `null` for all statuses.
  TicketStatus? get selectedStatusFilter => _selectedStatusFilter;

  /// Selected report type filter, or `null` for all types.
  TicketType? get selectedTypeFilter => _selectedTypeFilter;

  /// Whether data is currently loading.
  bool get isLoading => _isLoading;

  /// Whether offline reports are currently being uploaded to PostgreSQL.
  bool get isSyncingOffline => _isSyncingOffline;

  /// Whether the device currently has internet access.
  bool get isOnline => connectivityService.isOnline;

  /// Latest user-facing success/feedback message.
  String? get lastFeedbackMessage => _lastFeedbackMessage;

  /// Latest user-facing error message.
  String? get errorMessage => _errorMessage;

  /// Mailtrap email logs dispatched during this session.
  List<MailtrapDispatchSummary> get mailtrapLogs =>
      ticketRepository.mailtrapLogs;

  /// Count of open/unassigned tickets.
  int get openTicketsCount =>
      _allTickets.where((t) => t.status == TicketStatus.abierto).length;

  /// Count of tickets currently assigned or in progress.
  int get inProgressTicketsCount => _allTickets
      .where(
        (t) =>
            t.status == TicketStatus.asignadoTrabajador ||
            t.status == TicketStatus.asignadoServicio ||
            t.status == TicketStatus.enProceso,
      )
      .length;

  /// Count of closed tickets with finished-work photo evidence.
  int get closedTicketsCount =>
      _allTickets.where((t) => t.status == TicketStatus.cerrado).length;

  void _onConnectivityChanged() {
    notifyListeners();
  }

  Future<void> _handleAutomaticOfflineSync() async {
    final user = _activeUser;
    if (user == null) return;
    await syncOfflineReportsNow(user);
  }

  /// Loads tickets, global internet outage status, offline SQLite queue, and
  /// personnel lists for [user].
  Future<void> loadDashboardForUser(UserModel user) async {
    _activeUser = user;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (connectivityService.isOnline) {
        await ticketRepository.syncPendingOfflineReports(user);
      }
      _systemAlert = await ticketRepository.getSystemAlert();
      _pendingOfflineReports =
          await ticketRepository.getPendingOfflineReports();
      _allTickets = await ticketRepository.getTicketsForUser(user);
      _labOccupancySlots = await ticketRepository
          .getLaboratoryOccupancyForDate(_selectedOccupancyDate);

      if (user.role == UserRole.jefeUdi ||
          user.role == UserRole.trabajadorUdi) {
        _workers = await ticketRepository.getWorkers();
        if (user.role == UserRole.jefeUdi) {
          _pendingWorkerApprovals = await ticketRepository.getPendingWorkers();
        } else {
          _pendingWorkerApprovals = <UserModel>[];
        }
        _socialServiceStudents =
            await ticketRepository.getSocialServiceStudents();
        _allStudentAndSocialServiceUsers =
            await ticketRepository.getStudentsAndSocialService();
        if (canUserManageSocialServiceHours(user)) {
          final bundle = await ticketRepository.getSocialServiceHoursBundle();
          _socialServiceHours = bundle.hours;
          _socialServiceSummary = bundle.studentsSummary;
        } else {
          _socialServiceHours = <SocialServiceHourModel>[];
          _socialServiceSummary = <SocialServiceStudentSummaryModel>[];
        }
      } else if (user.role == UserRole.servicioSocial) {
        final bundle = await ticketRepository.getSocialServiceHoursBundle(
          studentId: user.id,
        );
        _socialServiceHours = bundle.hours;
      }
      await syncUserPushNotifications(user);
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Updates the real-time keyword search filter (RF2).
  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  /// Updates the status filter (RF2).
  void setStatusFilter(TicketStatus? status) {
    _selectedStatusFilter = status;
    notifyListeners();
  }

  /// Updates the category/type filter (RF2).
  void setTypeFilter(TicketType? type) {
    _selectedTypeFilter = type;
    notifyListeners();
  }

  /// Clears all active search and category filters.
  void clearFilters() {
    _searchQuery = '';
    _selectedStatusFilter = null;
    _selectedTypeFilter = null;
    notifyListeners();
  }

  /// Toggles simulated offline mode so the user can demonstrate SQLite offline
  /// report storage and automatic upload when internet returns.
  Future<void> toggleSimulatedOfflineMode(bool offline) async {
    await connectivityService.setSimulatedOfflineMode(offline);
    if (!offline && _activeUser != null) {
      await loadDashboardForUser(_activeUser!);
    } else {
      notifyListeners();
    }
  }

  /// Manually triggers synchronization of SQLite offline reports to PostgreSQL.
  Future<int> syncOfflineReportsNow(UserModel user) async {
    if (!connectivityService.isOnline) {
      _errorMessage =
          'Aún no hay conexión a internet. Los reportes siguen resguardados en SQLite.';
      notifyListeners();
      return 0;
    }

    _isSyncingOffline = true;
    notifyListeners();

    try {
      final count = await ticketRepository.syncPendingOfflineReports(user);
      _pendingOfflineReports =
          await ticketRepository.getPendingOfflineReports();
      _allTickets = await ticketRepository.getTicketsForUser(user);
      if (count > 0) {
        _lastFeedbackMessage =
            'Se sincronizaron $count reporte(s) guardados sin internet y se notificó por correo al Alumno y al Jefe UDI.';
      }
      return count;
    } finally {
      _isSyncingOffline = false;
      notifyListeners();
    }
  }

  /// Creates a new report (`malFuncionamiento` or `perdidaCorreo`).
  ///
  /// Automatically stores in SQLite if offline, or uploads to PostgreSQL and
  /// notifies Student + Jefe de la UDI via Mailtrap if online.
  Future<bool> createReport({
    required UserModel creator,
    required TicketType type,
    required String title,
    required String description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _lastFeedbackMessage = null;
    notifyListeners();

    try {
      final result = await ticketRepository.createReport(
        creator: creator,
        type: type,
        title: title,
        description: description,
        laboratory: laboratory,
        equipmentCode: equipmentCode,
        problemPhotoBase64: problemPhotoBase64,
      );

      _pendingOfflineReports =
          await ticketRepository.getPendingOfflineReports();
      _allTickets = await ticketRepository.getTicketsForUser(creator);

      if (result.savedOffline) {
        _lastFeedbackMessage =
            'Sin internet: Reporte guardado en SQLite local (${result.ticket.folio}). Se subirá automáticamente al reconectar.';
      } else {
        _lastFeedbackMessage =
            'Reporte ${result.ticket.folio} levantado. Se envió el correo de recibido a: ${result.notifiedEmails.join(" y ")}.';
      }
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Updates an existing ticket's details (RF2 CRUD Update).
  Future<bool> updateTicketDetails({
    required String ticketId,
    required String title,
    required String description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
  }) async {
    final user = _activeUser;
    if (user == null) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await ticketRepository.updateTicket(
        ticketId: ticketId,
        title: title,
        description: description,
        laboratory: laboratory,
        equipmentCode: equipmentCode,
        problemPhotoBase64: problemPhotoBase64,
      );
      _allTickets = await ticketRepository.getTicketsForUser(user);
      _lastFeedbackMessage = 'Reporte actualizado exitosamente.';
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Deletes a ticket after confirmation (RF2 CRUD Delete).
  Future<bool> deleteTicket(String ticketId) async {
    final user = _activeUser;
    if (user == null) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await ticketRepository.deleteTicket(ticketId);
      _pendingOfflineReports =
          await ticketRepository.getPendingOfflineReports();
      _allTickets = await ticketRepository.getTicketsForUser(user);
      _lastFeedbackMessage = 'Reporte eliminado correctamente.';
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Jefe de la UDI button: Toggles the Global Internet Outage Alert for all students.
  Future<bool> toggleGlobalInternetOutage({
    required UserModel jefeUser,
    required bool active,
    String? customMessage,
  }) async {
    _errorMessage = null;
    try {
      _systemAlert = await ticketRepository.setInternetOutageAlert(
        active: active,
        message: customMessage ?? _systemAlert.outageMessage,
        actor: jefeUser,
      );
      _lastFeedbackMessage = active
          ? 'Alerta Global de Falla en Internet ACTIVADA para todos los alumnos de la ESCOM.'
          : 'Alerta Global de Falla en Internet DESACTIVADA. Servicio restablecido.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Jefe de la UDI manual worker assignment.
  Future<bool> assignToWorker({
    required String ticketId,
    required String workerId,
  }) async {
    final user = _activeUser;
    if (user == null) return false;

    try {
      final updated = await ticketRepository.assignTicketToWorker(
        ticketId: ticketId,
        workerId: workerId,
      );
      _allTickets = await ticketRepository.getTicketsForUser(user);
      _workers = await ticketRepository.getWorkers();
      _lastFeedbackMessage =
          'Ticket ${updated.folio} asignado manualmente a ${updated.assignedWorkerName}.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Jefe de la UDI button "Mandar a elemento": Auto-assigns a single ticket to
  /// the UDI worker with the lowest active workload.
  Future<bool> autoAssignSingleTicket(String ticketId) async {
    final user = _activeUser;
    if (user == null) return false;

    try {
      final updated =
          await ticketRepository.autoAssignTicketToWorker(ticketId);
      _allTickets = await ticketRepository.getTicketsForUser(user);
      _workers = await ticketRepository.getWorkers();
      _lastFeedbackMessage =
          'Auto-asignado por menor carga: ${updated.folio} → ${updated.assignedWorkerName}.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Jefe de la UDI button "Mandar todos los pendientes a los elementos":
  /// Distributes all unassigned open tickets across UDI workers balanced by
  /// lowest workload.
  Future<int> autoAssignAllPending() async {
    final user = _activeUser;
    if (user == null) return 0;

    try {
      final assigned = await ticketRepository.autoAssignAllPendingTickets();
      _allTickets = await ticketRepository.getTicketsForUser(user);
      _workers = await ticketRepository.getWorkers();
      _lastFeedbackMessage = assigned.isEmpty
          ? 'No hay tickets abiertos sin asignar en este momento.'
          : 'Se distribuyeron automáticamente ${assigned.length} ticket(s) entre los trabajadores de la UDI.';
      notifyListeners();
      return assigned.length;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return 0;
    }
  }

  /// Trabajador de la UDI (or Jefe) assigns a ticket to a Social Service student.
  Future<bool> assignToSocialService({
    required String ticketId,
    required String socialServiceUserId,
  }) async {
    final user = _activeUser;
    if (user == null) return false;

    try {
      final updated = await ticketRepository.assignTicketToSocialService(
        ticketId: ticketId,
        socialServiceUserId: socialServiceUserId,
      );
      _allTickets = await ticketRepository.getTicketsForUser(user);
      _socialServiceStudents =
          await ticketRepository.getSocialServiceStudents();
      _lastFeedbackMessage =
          'Ticket ${updated.folio} asignado a Servicio Social: ${updated.assignedSocialServiceName}.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Closes a ticket with a mandatory photo of the finished work (`resolutionPhotoBase64`).
  ///
  /// Available to `trabajador_udi`, `servicio_social`, and `jefe_udi`.
  /// Sends Mailtrap closure confirmation emails to:
  /// 1. The person who closed the report (`closer.email`)
  /// 2. The Jefe de la UDI
  /// 3. The Student who originally reported it (`ticket.createdByEmail`)
  Future<bool> closeTicketWithPhoto({
    required String ticketId,
    required UserModel closer,
    required String resolutionPhotoBase64,
    String? resolutionNotes,
  }) async {
    if (resolutionPhotoBase64.trim().isEmpty) {
      _errorMessage =
          'Es obligatorio adjuntar una foto del trabajo terminado para cerrar el reporte.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await ticketRepository.closeTicket(
        ticketId: ticketId,
        closer: closer,
        resolutionPhotoBase64: resolutionPhotoBase64,
        resolutionNotes: resolutionNotes,
      );
      _allTickets = await ticketRepository.getTicketsForUser(closer);
      _workers = await ticketRepository.getWorkers();
      _socialServiceStudents =
          await ticketRepository.getSocialServiceStudents();
      _lastFeedbackMessage =
          'Ticket ${result.ticket.folio} cerrado con evidencia fotográfica. Se envió un correo a: ${result.notifiedEmails.join(", ")}.';
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Polls relevant email-backed notifications for [user] and shows local push
  /// notifications on the device if the user is logged in.
  Future<int> syncUserPushNotifications(UserModel user) async {
    try {
      return await ticketRepository.syncUserPushNotifications(user);
    } on Object {
      return 0;
    }
  }

  /// Clears feedback banners.
  void clearFeedback() {
    _lastFeedbackMessage = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Updates the real-time name/boleta filter for students and social service.
  void setStudentNameSearchQuery(String query) {
    _studentNameSearchQuery = query;
    notifyListeners();
  }

  /// Checks whether an active report already exists for [laboratory] + [equipmentCode].
  Future<TicketModel?> checkActiveDuplicate({
    required String laboratory,
    required String equipmentCode,
  }) {
    return ticketRepository.checkActiveDuplicateTicket(
      laboratory: laboratory,
      equipmentCode: equipmentCode,
    );
  }

  /// Jefe de la UDI action: Modifies a user's type from `alumno` to `servicio_social`
  /// (or back to `alumno`).
  Future<bool> changeStudentRole({
    required String targetUserId,
    required UserRole newRole,
  }) async {
    try {
      final updated = await ticketRepository.changeUserRole(
        targetUserId: targetUserId,
        newRole: newRole,
      );
      _allStudentAndSocialServiceUsers =
          await ticketRepository.getStudentsAndSocialService();
      _socialServiceStudents =
          await ticketRepository.getSocialServiceStudents();
      if (_activeUser != null && canUserManageSocialServiceHours(_activeUser!)) {
        final bundle = await ticketRepository.getSocialServiceHoursBundle();
        _socialServiceHours = bundle.hours;
        _socialServiceSummary = bundle.studentsSummary;
      }
      _lastFeedbackMessage =
          'Tipo de usuario de ${updated.fullName} cambiado a ${newRole.displayName}.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Jefe de la UDI action: Approves a verified `trabajador_udi` registration.
  Future<bool> approveWorkerRegistration(String workerUserId) async {
    try {
      final approved = await ticketRepository.approveWorker(workerUserId);
      _pendingWorkerApprovals = await ticketRepository.getPendingWorkers();
      _workers = await ticketRepository.getWorkers();
      _lastFeedbackMessage =
          'Solicitud aprobada: ${approved.fullName} ya puede acceder como Trabajador de la UDI.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Jefe de la UDI action: Rejects and removes an unapproved `trabajador_udi` request.
  Future<bool> rejectWorkerRegistration(UserModel pendingWorker) async {
    try {
      await ticketRepository.rejectWorker(pendingWorker.id);
      _pendingWorkerApprovals = await ticketRepository.getPendingWorkers();
      _lastFeedbackMessage =
          'Solicitud de ${pendingWorker.fullName} rechazada.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Jefe de la UDI action: Selects or changes which single UDI worker can register social service hours.
  Future<bool> setDesignatedHoursWorker({
    required UserModel worker,
    required UserModel jefeUser,
  }) async {
    try {
      _systemAlert = await ticketRepository.setDesignatedHoursWorker(
        worker: worker,
        updatedByUserId: jefeUser.id,
      );
      _lastFeedbackMessage =
          '${worker.fullName} fue designado como el trabajador encargado de registrar horas de Servicio Social.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Registers social service hours from [checkIn] and [checkOut] timestamps.
  Future<bool> recordHoursForSocialService({
    required UserModel student,
    required UserModel recorder,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  }) async {
    try {
      final result = await ticketRepository.recordSocialServiceHours(
        student: student,
        recorder: recorder,
        checkIn: checkIn,
        checkOut: checkOut,
        activityDescription: activityDescription,
      );
      final bundle = await ticketRepository.getSocialServiceHoursBundle();
      _socialServiceHours = bundle.hours;
      _socialServiceSummary = bundle.studentsSummary;
      _lastFeedbackMessage = result.completionNotified.isNotEmpty
          ? '¡${student.fullName} completó sus 480 hrs! Se notificó por correo a: ${result.completionNotified.join(" y ")}.'
          : 'Registradas ${result.record.hours.toStringAsFixed(2)} hrs para ${student.fullName} (Entrada/Salida).';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Edits an existing social service hour record (`checkIn` & `checkOut`).
  Future<bool> updateSocialServiceHourEntry({
    required String recordId,
    required UserModel actor,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  }) async {
    try {
      final result = await ticketRepository.updateSocialServiceHours(
        recordId: recordId,
        actor: actor,
        checkIn: checkIn,
        checkOut: checkOut,
        activityDescription: activityDescription,
      );
      final bundle = await ticketRepository.getSocialServiceHoursBundle();
      _socialServiceHours = bundle.hours;
      _socialServiceSummary = bundle.studentsSummary;
      _lastFeedbackMessage = result.completionNotified.isNotEmpty
          ? 'Registro actualizado y ¡480 hrs completadas! Correo enviado a: ${result.completionNotified.join(" y ")}.'
          : 'Registro de horas actualizado (${result.record.hours.toStringAsFixed(2)} hrs).';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Deletes a social service hour record.
  Future<bool> deleteSocialServiceHourEntry({
    required String recordId,
    required UserModel actor,
  }) async {
    try {
      await ticketRepository.deleteSocialServiceHours(
        recordId: recordId,
        actor: actor,
      );
      final bundle = await ticketRepository.getSocialServiceHoursBundle();
      _socialServiceHours = bundle.hours;
      _socialServiceSummary = bundle.studentsSummary;
      _lastFeedbackMessage = 'Registro de horas eliminado correctamente.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Changes the selected date (`YYYY-MM-DD`) for the daily ESCOM lab occupancy table.
  Future<void> selectOccupancyDate(String date) async {
    _selectedOccupancyDate = date;
    notifyListeners();
    try {
      _labOccupancySlots =
          await ticketRepository.getLaboratoryOccupancyForDate(date);
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      notifyListeners();
    }
  }

  /// Dichotomous laboratory occupancy update (`isOccupied` true/false) for an ESCOM hour slot.
  Future<bool> setLaboratorySlotOccupancy({
    required String labCode,
    required String hourSlot,
    required bool isOccupied,
    required String updatedByName,
    String? recordDate,
  }) async {
    final targetDate = recordDate ?? _selectedOccupancyDate;
    try {
      final updated = await ticketRepository.setLaboratorySlotOccupancy(
        labCode: labCode,
        recordDate: targetDate,
        hourSlot: hourSlot,
        isOccupied: isOccupied,
        updatedByName: updatedByName,
      );
      _labOccupancySlots =
          await ticketRepository.getLaboratoryOccupancyForDate(targetDate);
      _lastFeedbackMessage =
          '${updated.labName} [$hourSlot]: ${updated.isOccupied ? "OCUPADO" : "LIBRE"}.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Alumno de Servicio Social action: Requests help from other UDI personnel
  /// to solve a problem on an assigned ticket.
  Future<bool> requestHelpFromUdi({
    required String ticketId,
    required UserModel requester,
    required String notes,
  }) async {
    try {
      final updated = await ticketRepository.requestHelpOnTicket(
        ticketId: ticketId,
        requester: requester,
        notes: notes,
      );
      _allTickets = await ticketRepository.getTicketsForUser(requester);
      _lastFeedbackMessage =
          'Solicitud de ayuda enviada al personal de la UDI para el ticket ${updated.folio}.';
      notifyListeners();
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    connectivityService.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
