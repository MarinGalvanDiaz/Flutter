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
    this.emailVerified = true,
    this.isApproved = true,
    this.verificationCode,
    this.verificationExpiresAt,
    this.resetTokenHash,
    this.resetTokenExpiresAt,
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
  final bool emailVerified;
  final bool isApproved;
  final String? verificationCode;
  final DateTime? verificationExpiresAt;
  final String? resetTokenHash;
  final DateTime? resetTokenExpiresAt;
  final DateTime createdAt;
  final int activeAssignedTickets;

  /// Converts this user to a safe JSON map (excluding [passwordHash], [verificationCode], and [resetTokenHash]).
  Map<String, Object?> toSafeJson() => <String, Object?>{
        'id': id,
        'identifier': identifier,
        'fullName': fullName,
        'email': email,
        'role': role,
        'avatarUrl': avatarUrl,
        'phone': phone,
        'isActive': isActive,
        'emailVerified': emailVerified,
        'isApproved': isApproved,
        'activeAssignedTickets': activeAssignedTickets,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  /// Returns a copy with updated fields.
  UserRecord copyWith({
    String? identifier,
    String? fullName,
    String? email,
    String? passwordHash,
    String? role,
    String? avatarUrl,
    String? phone,
    bool? isActive,
    bool? emailVerified,
    bool? isApproved,
    String? verificationCode,
    DateTime? verificationExpiresAt,
    bool clearVerificationCode = false,
    String? resetTokenHash,
    DateTime? resetTokenExpiresAt,
    bool clearResetToken = false,
    int? activeAssignedTickets,
  }) {
    return UserRecord(
      id: id,
      identifier: identifier ?? this.identifier,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      phone: phone ?? this.phone,
      isActive: isActive ?? this.isActive,
      emailVerified: emailVerified ?? this.emailVerified,
      isApproved: isApproved ?? this.isApproved,
      verificationCode: clearVerificationCode
          ? null
          : (verificationCode ?? this.verificationCode),
      verificationExpiresAt: clearVerificationCode
          ? null
          : (verificationExpiresAt ?? this.verificationExpiresAt),
      resetTokenHash:
          clearResetToken ? null : (resetTokenHash ?? this.resetTokenHash),
      resetTokenExpiresAt: clearResetToken
          ? null
          : (resetTokenExpiresAt ?? this.resetTokenExpiresAt),
      createdAt: createdAt,
      activeAssignedTickets:
          activeAssignedTickets ?? this.activeAssignedTickets,
    );
  }
}

/// Official catalog of ESCOM laboratories, equipment codes, and 1.5h ESCOM blocks.
class EscomCatalog {
  static const double targetSocialServiceHours = 480.0;

  static const Map<String, String> laboratories = <String, String>{
    '1104': '1104: Laboratorio de Redes',
    '1105': '1105: Laboratorio de programación 1',
    '1106': '1106: Laboratorio de programación 2',
    '1107': '1107: Laboratorio de programación 3',
    '2104': '2104: Laboratorio de sistemas 1',
    '2105': '2105: Laboratorio de sistemas 2',
    '2106': '2106: Laboratorio de sistemas 3',
    '2107': '2107: Laboratorio de sistemas 4',
    '3012': '3012: Laboratorio de ciencia de datos 1',
    '3013': '3013: Laboratorio de ciencia de datos 2',
    '4012': '4012: Laboratorio de IA 1',
    '4013': '4013: Laboratorio de IA 2',
  };

  static const List<String> escomHourSlots = <String>[
    '07:00 - 08:30',
    '08:30 - 10:00',
    '10:30 - 12:00',
    '12:00 - 13:30',
    '13:30 - 15:00',
    '15:00 - 16:30',
    '16:30 - 18:00',
    '18:30 - 20:00',
    '20:00 - 21:30',
  ];

  /// Valid equipment codes per laboratory: PC-01..PC-37, Proyector, A/C.
  static List<String> get validEquipmentCodes => <String>[
        for (var i = 1; i <= 37; i++) 'PC-${i.toString().padLeft(2, '0')}',
        'Proyector',
        'A/C',
      ];
}

/// Represents the global internet outage banner state and system settings controlled by `jefe_udi`.
class SystemAlertRecord {
  /// Creates a [SystemAlertRecord].
  const SystemAlertRecord({
    required this.internetOutageActive,
    required this.outageMessage,
    required this.updatedAt,
    this.updatedBy,
    this.designatedHoursWorkerId,
    this.designatedHoursWorkerName,
  });

  final bool internetOutageActive;
  final String outageMessage;
  final String? updatedBy;
  final String? designatedHoursWorkerId;
  final String? designatedHoursWorkerName;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'internetOutageActive': internetOutageActive,
        'outageMessage': outageMessage,
        'updatedBy': updatedBy,
        'designatedHoursWorkerId': designatedHoursWorkerId,
        'designatedHoursWorkerName': designatedHoursWorkerName,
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

/// Represents a record of social service hours calculated from entry & exit times.
class SocialServiceHourRecord {
  /// Creates a [SocialServiceHourRecord].
  const SocialServiceHourRecord({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.studentBoleta,
    required this.recordedById,
    required this.recordedByName,
    required this.checkIn,
    required this.checkOut,
    required this.hours,
    required this.workDate,
    this.activityDescription = '',
  });

  final String id;
  final String studentId;
  final String studentName;
  final String studentBoleta;
  final String recordedById;
  final String recordedByName;
  final DateTime checkIn;
  final DateTime checkOut;
  final double hours;
  final String activityDescription;
  final DateTime workDate;

  /// Calculates decimal hours between [checkIn] and [checkOut] rounded to 2 decimals.
  static double calculateHours(DateTime checkIn, DateTime checkOut) {
    final minutes = checkOut.difference(checkIn).inMinutes;
    if (minutes <= 0) {
      throw ArgumentError(
        'La hora de salida debe ser posterior a la hora de entrada.',
      );
    }
    final raw = minutes / 60.0;
    if (raw > 24.0) {
      throw ArgumentError(
        'Un registro individual no puede exceder 24 horas continuas.',
      );
    }
    return double.parse(raw.toStringAsFixed(2));
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'studentId': studentId,
        'studentName': studentName,
        'studentBoleta': studentBoleta,
        'recordedById': recordedById,
        'recordedByName': recordedByName,
        'checkIn': checkIn.toUtc().toIso8601String(),
        'checkOut': checkOut.toUtc().toIso8601String(),
        'hours': hours,
        'activityDescription': activityDescription,
        'workDate': workDate.toUtc().toIso8601String(),
      };
}

/// Represents dichotomous occupancy (Occupied / Free) of an ESCOM lab for a date & ESCOM hour block.
class LaboratorySlotOccupancyRecord {
  /// Creates a [LaboratorySlotOccupancyRecord].
  const LaboratorySlotOccupancyRecord({
    required this.id,
    required this.labCode,
    required this.labName,
    required this.recordDate,
    required this.hourSlot,
    required this.isOccupied,
    required this.updatedAt,
    this.updatedByName,
  });

  final String id;
  final String labCode;
  final String labName;
  final String recordDate;
  final String hourSlot;
  final bool isOccupied;
  final String? updatedByName;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'labCode': labCode,
        'labName': labName,
        'recordDate': recordDate,
        'hourSlot': hourSlot,
        'isOccupied': isOccupied,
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
