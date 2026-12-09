import 'package:flutter/foundation.dart';

import '../../../../data/repositories/ticket_repository.dart';
import '../../../../data/services/api_client_service.dart';
import '../../../../data/services/connectivity_sync_service.dart';
import '../../../../domain/models/pending_report_model.dart';
import '../../../../domain/models/system_alert_model.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';

/// ViewModel MVVM que gestiona el CRUD de tickets, búsqueda y filtrado en tiempo real (RF2),
/// auto-asignación e interruptor global de falla de internet del Jefe UDI, asignación de
/// servicio social por Trabajador UDI, cierre con foto obligatoria y persistencia sin conexión
/// en SQLite con sincronización automática en segundo plano.
class TicketsViewModel extends ChangeNotifier {
  /// Crea una instancia de [TicketsViewModel] y suscribe la escucha de conectividad.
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

  /// Todos los tickets cargados para el usuario activo antes de aplicar búsqueda o filtros en cliente.
  List<TicketModel> get allTickets => _allTickets;

  /// Tickets filtrados y ordenados en tiempo real según [_searchQuery],
  /// [_selectedStatusFilter] y [_selectedTypeFilter] (RF2).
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

  /// Reportes almacenados actualmente en SQLite local en espera de conexión a internet.
  List<PendingReportModel> get pendingOfflineReports => _pendingOfflineReports;

  /// Trabajadores activos de la UDI ordenados de menor a mayor carga de tickets activos.
  List<UserModel> get workers => _workers;

  /// Cuentas verificadas de `trabajador_udi` en espera de aprobación del Jefe de la UDI.
  List<UserModel> get pendingWorkerApprovals => _pendingWorkerApprovals;

  /// Estudiantes activos de Servicio Social ordenados de menor a mayor carga de tickets activos.
  List<UserModel> get socialServiceStudents => _socialServiceStudents;

  /// Todos los usuarios registrados con rol `alumno` o `servicio_social` filtrados por [_studentNameSearchQuery].
  List<UserModel> get allStudentAndSocialServiceUsers {
    final q = _studentNameSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return _allStudentAndSocialServiceUsers;
    return _allStudentAndSocialServiceUsers.where((u) {
      return u.fullName.toLowerCase().contains(q) ||
          u.identifier.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();
  }

  /// Estudiantes activos de Servicio Social filtrados por [_studentNameSearchQuery].
  List<UserModel> get filteredSocialServiceStudents {
    final q = _studentNameSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return _socialServiceStudents;
    return _socialServiceStudents.where((u) {
      return u.fullName.toLowerCase().contains(q) ||
          u.identifier.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();
  }

  /// Consulta de búsqueda usada por el Jefe UDI para filtrar alumnos o servicio social por nombre.
  String get studentNameSearchQuery => _studentNameSearchQuery;

  /// Filas de resumen de horas para todos los estudiantes de Servicio Social (filtradas por [_studentNameSearchQuery]).
  List<SocialServiceStudentSummaryModel> get socialServiceSummary {
    final q = _studentNameSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return _socialServiceSummary;
    return _socialServiceSummary.where((s) {
      return s.fullName.toLowerCase().contains(q) ||
          s.identifier.toLowerCase().contains(q) ||
          s.email.toLowerCase().contains(q);
    }).toList();
  }

  /// Registros de horas de servicio social del estudiante activo o de todos los estudiantes.
  List<SocialServiceHourModel> get socialServiceHours => _socialServiceHours;

  /// Devuelve los registros de horas pertenecientes al estudiante con [studentId].
  List<SocialServiceHourModel> hoursForStudent(String studentId) =>
      _socialServiceHours.where((h) => h.studentId == studentId).toList();

  /// Total de horas acumuladas presentes en [_socialServiceHours].
  double get totalSocialServiceHours =>
      _socialServiceHours.fold<double>(0.0, (sum, item) => sum + item.hours);

  /// Indica si [user] tiene autorización para consultar y registrar/editar/eliminar horas de servicio social.
  /// Solo se permite al `jefe_udi` y al único `trabajador_udi` designado por la Jefatura.
  bool canUserManageSocialServiceHours(UserModel user) {
    if (user.role == UserRole.jefeUdi) return true;
    if (user.role == UserRole.trabajadorUdi) {
      return user.id == _systemAlert.designatedHoursWorkerId;
    }
    return false;
  }

  /// Fecha seleccionada actualmente (`YYYY-MM-DD`) para la tabla de ocupación de laboratorios.
  String get selectedOccupancyDate => _selectedOccupancyDate;

  /// Bloques de ocupación dicotómica (12 laboratorios x 9 horas ESCOM) para [_selectedOccupancyDate].
  List<LaboratorySlotOccupancyModel> get labOccupancySlots =>
      _labOccupancySlots;

  /// Auxiliar de consulta para saber si [labCode] está ocupado en [hourSlot] durante [_selectedOccupancyDate].
  bool isLabSlotOccupied(String labCode, String hourSlot) {
    for (final s in _labOccupancySlots) {
      if (s.labCode == labCode && s.hourSlot == hourSlot) {
        return s.isOccupied;
      }
    }
    return false;
  }

  /// Estado de la alerta global de falla en internet controlada por `jefe_udi`.
  SystemAlertModel get systemAlert => _systemAlert;

  /// Cadena actual de búsqueda por palabra clave.
  String get searchQuery => _searchQuery;

  /// Filtro de estado seleccionado, o `null` para mostrar todos los estados.
  TicketStatus? get selectedStatusFilter => _selectedStatusFilter;

  /// Filtro de tipo de reporte seleccionado, o `null` para mostrar todos los tipos.
  TicketType? get selectedTypeFilter => _selectedTypeFilter;

  /// Indica si hay una carga de datos en progreso.
  bool get isLoading => _isLoading;

  /// Indica si se están subiendo reportes locales de SQLite hacia PostgreSQL.
  bool get isSyncingOffline => _isSyncingOffline;

  /// Indica si el dispositivo cuenta actualmente con acceso a internet.
  bool get isOnline => connectivityService.isOnline;

  /// Último mensaje de éxito o retroalimentación dirigido al usuario.
  String? get lastFeedbackMessage => _lastFeedbackMessage;

  /// Último mensaje de error dirigido al usuario.
  String? get errorMessage => _errorMessage;

  /// Registros de correos enviados mediante Mailtrap durante la sesión actual.
  List<MailtrapDispatchSummary> get mailtrapLogs =>
      ticketRepository.mailtrapLogs;

  /// Conteo de tickets abiertos y aún sin asignar.
  int get openTicketsCount =>
      _allTickets.where((t) => t.status == TicketStatus.abierto).length;

  /// Conteo de tickets asignados a personal o actualmente en proceso.
  int get inProgressTicketsCount => _allTickets
      .where(
        (t) =>
            t.status == TicketStatus.asignadoTrabajador ||
            t.status == TicketStatus.asignadoServicio ||
            t.status == TicketStatus.enProceso,
      )
      .length;

  /// Conteo de tickets cerrados con evidencia fotográfica de trabajo terminado.
  int get closedTicketsCount =>
      _allTickets.where((t) => t.status == TicketStatus.cerrado).length;

  void _onConnectivityChanged() {
    notifyListeners();
  }

  /// Sincroniza automáticamente la cola pendiente de SQLite cuando regresa la conexión.
  Future<void> _handleAutomaticOfflineSync() async {
    final user = _activeUser;
    if (user == null) return;
    await syncOfflineReportsNow(user);
  }

  /// Carga tickets, estado de falla global de internet, cola offline de SQLite
  /// y listas operativas de personal y horarios para [user].
  Future<void> loadDashboardForUser(UserModel user) async {
    _activeUser = user;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Si hay red, intenta sincronizar los reportes locales antes de consultar el tablero.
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

  /// Actualiza el filtro de búsqueda por palabra clave en tiempo real (RF2).
  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  /// Actualiza el filtro por estado del ticket (RF2).
  void setStatusFilter(TicketStatus? status) {
    _selectedStatusFilter = status;
    notifyListeners();
  }

  /// Actualiza el filtro por categoría o tipo de reporte (RF2).
  void setTypeFilter(TicketType? type) {
    _selectedTypeFilter = type;
    notifyListeners();
  }

  /// Limpia todos los filtros de búsqueda, estado y categoría activos.
  void clearFilters() {
    _searchQuery = '';
    _selectedStatusFilter = null;
    _selectedTypeFilter = null;
    notifyListeners();
  }

  /// Alterna el modo sin conexión simulado para demostrar el resguardo local en SQLite
  /// y la carga automática al restablecerse el internet.
  Future<void> toggleSimulatedOfflineMode(bool offline) async {
    await connectivityService.setSimulatedOfflineMode(offline);
    if (!offline && _activeUser != null) {
      await loadDashboardForUser(_activeUser!);
    } else {
      notifyListeners();
    }
  }

  /// Dispara manualmente la sincronización de reportes pendientes en SQLite hacia PostgreSQL.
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

  /// Crea un nuevo reporte (`malFuncionamiento` o `perdidaCorreo`).
  ///
  /// Lo guarda automáticamente en SQLite si no hay red, o lo sube a PostgreSQL y
  /// notifica por Mailtrap al Alumno y al Jefe de la UDI si hay conexión.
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

  /// Actualiza los detalles de un ticket existente (CRUD Update en RF2).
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

  /// Elimina un ticket tras la confirmación del usuario (CRUD Delete en RF2).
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

  /// Acción del Jefe de la UDI: activa o desactiva la alerta global de falla en internet para todos los alumnos.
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

  /// Asignación manual de un trabajador de la UDI por parte del Jefe de la UDI.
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

  /// Acción del Jefe de la UDI "Mandar a elemento": auto-asigna un ticket al
  /// trabajador de la UDI con menor carga de trabajo activa.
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

  /// Acción del Jefe de la UDI "Mandar todos los pendientes a los elementos":
  /// distribuye todos los tickets abiertos sin asignar entre trabajadores de la UDI
  /// balanceando por la menor carga activa.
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

  /// Permite al Trabajador de la UDI (o al Jefe) delegar un ticket a un estudiante de Servicio Social.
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

  /// Cierra un ticket adjuntando obligatoriamente la fotografía del trabajo terminado (`resolutionPhotoBase64`).
  ///
  /// Disponible para `trabajador_udi`, `servicio_social` y `jefe_udi`.
  /// Envía correos de confirmación vía Mailtrap a:
  /// 1. Quien cerró el reporte (`closer.email`)
  /// 2. El Jefe de la UDI
  /// 3. El alumno que levantó el reporte originalmente (`ticket.createdByEmail`)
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

  /// Consulta notificaciones relevantes respaldadas por correo para [user] y muestra
  /// notificaciones locales en el dispositivo si el usuario tiene sesión activa.
  Future<int> syncUserPushNotifications(UserModel user) async {
    try {
      return await ticketRepository.syncUserPushNotifications(user);
    } on Object {
      return 0;
    }
  }

  /// Limpia los banners de mensajes de retroalimentación y error.
  void clearFeedback() {
    _lastFeedbackMessage = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Actualiza el filtro en tiempo real por nombre o boleta para alumnos y servicio social.
  void setStudentNameSearchQuery(String query) {
    _studentNameSearchQuery = query;
    notifyListeners();
  }

  /// Verifica si ya existe un reporte activo para la combinación [laboratory] + [equipmentCode].
  Future<TicketModel?> checkActiveDuplicate({
    required String laboratory,
    required String equipmentCode,
  }) {
    return ticketRepository.checkActiveDuplicateTicket(
      laboratory: laboratory,
      equipmentCode: equipmentCode,
    );
  }

  /// Acción del Jefe de la UDI: cambia el rol de un usuario de `alumno` a `servicio_social`
  /// (o lo revierte a `alumno`).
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

  /// Acción del Jefe de la UDI: aprueba el registro de un `trabajador_udi` con correo verificado.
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

  /// Acción del Jefe de la UDI: rechaza y elimina una solicitud pendiente de `trabajador_udi`.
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

  /// Acción del Jefe de la UDI: selecciona o cambia al único trabajador de la UDI facultado para registrar horas de Servicio Social.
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

  /// Registra horas de servicio social a partir de las marcas de tiempo [checkIn] y [checkOut].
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

  /// Edita un registro existente de horas de servicio social (`checkIn` y `checkOut`).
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

  /// Elimina un registro de horas de servicio social.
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

  /// Cambia la fecha seleccionada (`YYYY-MM-DD`) para la tabla diaria de ocupación de laboratorios ESCOM.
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

  /// Actualización dicotómica de ocupación de laboratorio (`isOccupied` verdadero/falso) para un bloque de Hora ESCOM.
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

  /// Acción de Alumno de Servicio Social: solicita apoyo al resto del personal de la UDI
  /// para resolver un problema en un ticket asignado.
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
