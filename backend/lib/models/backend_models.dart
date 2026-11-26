/// Enumerates the four user roles in the UDI ESCOM system.
class UserRoles {
  static const String jefeUdi = 'jefe_udi';
  static const String trabajadorUdi = 'trabajador_udi';
  static const String servicioSocial = 'servicio_social';
  static const String alumno = 'alumno';

  static const List<String> all = <String>[
    jefeUdi,
    trabajadorUdi,
    servicioSocial,
    alumno,
  ];

  /// Whether [role] is allowed to close tickets (`jefe_udi`, `trabajador_udi`, `servicio_social`).
  static bool canCloseTickets(String role) =>
      role == jefeUdi || role == trabajadorUdi || role == servicioSocial;
}

/// Enumerates the two report types allowed for ESCOM students.
class TicketTypes {
  static const String malFuncionamiento = 'mal_funcionamiento';
  static const String perdidaCorreo = 'perdida_correo';

  static const List<String> all = <String>[
    malFuncionamiento,
    perdidaCorreo,
  ];
}

/// Enumerates the lifecycle states of a ticket.
class TicketStatuses {
  static const String abierto = 'abierto';
  static const String asignadoTrabajador = 'asignado_trabajador';
  static const String asignadoServicio = 'asignado_servicio';
  static const String enProceso = 'en_proceso';
  static const String cerrado = 'cerrado';

  static const List<String> all = <String>[
    abierto,
    asignadoTrabajador,
    asignadoServicio,
    enProceso,
    cerrado,
  ];
}

/// Represents a user stored in PostgreSQL.
class UserRecord {
  /// Creates a [UserRecord].
  const UserRecord({
    required this.id,
    required this.identifier,
    required this.fullName,
    required this.email,
    required this.passwordHash,
    required this.role,
    required this.createdAt,
    this.avatarUrl,
    this.phone,
    this.isActive = true,
    this.activeAssignedTickets = 0,
  });

  final String id;
  final String identifier;
  final String fullName;
  final String email;
  final String passwordHash;
  final String role;
  final String? avatarUrl;
  final String? phone;
  final bool isActive;
  final DateTime createdAt;
  final int activeAssignedTickets;

  /// Converts this user to a safe JSON map (excluding [passwordHash]).
  Map<String, Object?> toSafeJson() => <String, Object?>{
        'id': id,
        'identifier': identifier,
        'fullName': fullName,
        'email': email,
        'role': role,
        'avatarUrl': avatarUrl,
        'phone': phone,
        'isActive': isActive,
        'activeAssignedTickets': activeAssignedTickets,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  /// Returns a copy with updated fields.
  UserRecord copyWith({
    String? fullName,
    String? email,
    String? passwordHash,
    String? role,
    String? avatarUrl,
    String? phone,
    bool? isActive,
    int? activeAssignedTickets,
  }) {
    return UserRecord(
      id: id,
      identifier: identifier,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      phone: phone ?? this.phone,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      activeAssignedTickets:
          activeAssignedTickets ?? this.activeAssignedTickets,
    );
  }
}

/// Represents the global internet outage banner state controlled by `jefe_udi`.
class SystemAlertRecord {
  /// Creates a [SystemAlertRecord].
  const SystemAlertRecord({
    required this.internetOutageActive,
    required this.outageMessage,
    required this.updatedAt,
    this.updatedBy,
  });

  final bool internetOutageActive;
  final String outageMessage;
  final String? updatedBy;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'internetOutageActive': internetOutageActive,
        'outageMessage': outageMessage,
        'updatedBy': updatedBy,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// Represents an incidence report (ticket) in the UDI ESCOM system.
class TicketRecord {
  /// Creates a [TicketRecord].
  const TicketRecord({
    required this.id,
    required this.folio,
    required this.type,
    required this.status,
    required this.title,
    required this.description,
    required this.createdById,
    required this.createdByName,
    required this.createdByEmail,
    required this.createdByBoleta,
    required this.createdAt,
    required this.updatedAt,
    this.clientTempId,
    this.laboratory,
    this.equipmentCode,
    this.institutionalEmailRequested = false,
    this.problemPhotoBase64,
    this.resolutionPhotoBase64,
    this.resolutionNotes,
    this.assignedWorkerId,
    this.assignedWorkerName,
    this.assignedSocialServiceId,
    this.assignedSocialServiceName,
    this.closedById,
    this.closedByName,
    this.closedByEmail,
    this.helpRequested = false,
    this.helpRequestNotes,
    this.helpRequestedByName,
    this.createdOffline = false,
    this.assignedAt,
    this.closedAt,
  });

  final String id;
  final String folio;
  final String? clientTempId;
  final String type;
  final String status;
  final String title;
  final String description;
  final String? laboratory;
  final String? equipmentCode;
  final bool institutionalEmailRequested;
  final String? problemPhotoBase64;
  final String? resolutionPhotoBase64;
  final String? resolutionNotes;
  final String createdById;
  final String createdByName;
  final String createdByEmail;
  final String createdByBoleta;
  final String? assignedWorkerId;
  final String? assignedWorkerName;
  final String? assignedSocialServiceId;
  final String? assignedSocialServiceName;
  final String? closedById;
  final String? closedByName;
  final String? closedByEmail;
  final bool helpRequested;
  final String? helpRequestNotes;
  final String? helpRequestedByName;
  final bool createdOffline;
  final DateTime createdAt;
  final DateTime? assignedAt;
  final DateTime? closedAt;
  final DateTime updatedAt;

  /// Serializes this ticket to a JSON map.
  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'folio': folio,
        'clientTempId': clientTempId,
        'type': type,
        'status': status,
        'title': title,
        'description': description,
        'laboratory': laboratory,
        'equipmentCode': equipmentCode,
        'institutionalEmailRequested': institutionalEmailRequested,
        'problemPhotoBase64': problemPhotoBase64,
        'resolutionPhotoBase64': resolutionPhotoBase64,
        'resolutionNotes': resolutionNotes,
        'createdById': createdById,
        'createdByName': createdByName,
        'createdByEmail': createdByEmail,
        'createdByBoleta': createdByBoleta,
        'assignedWorkerId': assignedWorkerId,
        'assignedWorkerName': assignedWorkerName,
        'assignedSocialServiceId': assignedSocialServiceId,
        'assignedSocialServiceName': assignedSocialServiceName,
        'closedById': closedById,
        'closedByName': closedByName,
        'closedByEmail': closedByEmail,
        'helpRequested': helpRequested,
        'helpRequestNotes': helpRequestNotes,
        'helpRequestedByName': helpRequestedByName,
        'createdOffline': createdOffline,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'assignedAt': assignedAt?.toUtc().toIso8601String(),
        'closedAt': closedAt?.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  /// Returns an updated copy of this ticket.
  TicketRecord copyWith({
    String? status,
    String? title,
    String? description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
    String? resolutionPhotoBase64,
    String? resolutionNotes,
    String? assignedWorkerId,
    String? assignedWorkerName,
    String? assignedSocialServiceId,
    String? assignedSocialServiceName,
    String? closedById,
    String? closedByName,
    String? closedByEmail,
    bool? helpRequested,
    String? helpRequestNotes,
    String? helpRequestedByName,
    DateTime? assignedAt,
    DateTime? closedAt,
    DateTime? updatedAt,
  }) {
    return TicketRecord(
      id: id,
      folio: folio,
      clientTempId: clientTempId,
      type: type,
      status: status ?? this.status,
      title: title ?? this.title,
      description: description ?? this.description,
      laboratory: laboratory ?? this.laboratory,
      equipmentCode: equipmentCode ?? this.equipmentCode,
      institutionalEmailRequested: institutionalEmailRequested,
      problemPhotoBase64: problemPhotoBase64 ?? this.problemPhotoBase64,
      resolutionPhotoBase64:
          resolutionPhotoBase64 ?? this.resolutionPhotoBase64,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
      createdById: createdById,
      createdByName: createdByName,
      createdByEmail: createdByEmail,
      createdByBoleta: createdByBoleta,
      assignedWorkerId: assignedWorkerId ?? this.assignedWorkerId,
      assignedWorkerName: assignedWorkerName ?? this.assignedWorkerName,
      assignedSocialServiceId:
          assignedSocialServiceId ?? this.assignedSocialServiceId,
      assignedSocialServiceName:
          assignedSocialServiceName ?? this.assignedSocialServiceName,
      closedById: closedById ?? this.closedById,
      closedByName: closedByName ?? this.closedByName,
      closedByEmail: closedByEmail ?? this.closedByEmail,
      helpRequested: helpRequested ?? this.helpRequested,
      helpRequestNotes: helpRequestNotes ?? this.helpRequestNotes,
      helpRequestedByName: helpRequestedByName ?? this.helpRequestedByName,
      createdOffline: createdOffline,
      createdAt: createdAt,
      assignedAt: assignedAt ?? this.assignedAt,
      closedAt: closedAt ?? this.closedAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
    );
  }
}

/// Represents a record of social service hours registered by a UDI worker.
class SocialServiceHourRecord {
  /// Creates a [SocialServiceHourRecord].
  const SocialServiceHourRecord({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.studentBoleta,
    required this.recordedById,
    required this.recordedByName,
    required this.hours,
    required this.activityDescription,
    required this.workDate,
  });

  final String id;
  final String studentId;
  final String studentName;
  final String studentBoleta;
  final String recordedById;
  final String recordedByName;
  final double hours;
  final String activityDescription;
  final DateTime workDate;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'studentId': studentId,
        'studentName': studentName,
        'studentBoleta': studentBoleta,
        'recordedById': recordedById,
        'recordedByName': recordedByName,
        'hours': hours,
        'activityDescription': activityDescription,
        'workDate': workDate.toUtc().toIso8601String(),
      };
}

/// Represents the occupancy state of an ESCOM computer laboratory.
class LaboratoryStatusRecord {
  /// Creates a [LaboratoryStatusRecord].
  const LaboratoryStatusRecord({
    required this.id,
    required this.name,
    required this.isOccupied,
    required this.updatedAt,
    this.occupiedByGroup,
    this.subjectOrReason,
    this.updatedByName,
  });

  final String id;
  final String name;
  final bool isOccupied;
  final String? occupiedByGroup;
  final String? subjectOrReason;
  final String? updatedByName;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'isOccupied': isOccupied,
        'occupiedByGroup': occupiedByGroup,
        'subjectOrReason': subjectOrReason,
        'updatedByName': updatedByName,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// Represents a record of an email dispatched through Mailtrap.
class EmailLogRecord {
  /// Creates an [EmailLogRecord].
  const EmailLogRecord({
    required this.id,
    required this.eventType,
    required this.recipients,
    required this.subject,
    required this.deliveryStatus,
    required this.sentAt,
    this.ticketId,
    this.errorMessage,
  });

  final int id;
  final String? ticketId;
  final String eventType;
  final List<String> recipients;
  final String subject;
  final String deliveryStatus;
  final String? errorMessage;
  final DateTime sentAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'ticketId': ticketId,
        'eventType': eventType,
        'recipients': recipients,
        'subject': subject,
        'deliveryStatus': deliveryStatus,
        'errorMessage': errorMessage,
        'sentAt': sentAt.toUtc().toIso8601String(),
      };
}
