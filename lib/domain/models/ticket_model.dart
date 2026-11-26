/// Defines the two report categories available to ESCOM students.
enum TicketType {
  /// Equipment malfunction: requires a description and allows an optional photo.
  malFuncionamiento(
    'mal_funcionamiento',
    'Mal Funcionamiento de Equipo',
    'Reporta fallas en computadoras, monitores, periféricos o nodos de laboratorio.',
  ),

  /// Institutional email loss/request: requests the institutional email directly.
  perdidaCorreo(
    'perdida_correo',
    'Pérdida de Correo Institucional',
    'Solicita directamente la reposición o recuperación de tu cuenta @alumno.ipn.mx.',
  );

  const TicketType(this.apiValue, this.label, this.helperText);

  final String apiValue;
  final String label;
  final String helperText;

  static TicketType fromApi(String raw) {
    return raw == perdidaCorreo.apiValue
        ? TicketType.perdidaCorreo
        : TicketType.malFuncionamiento;
  }
}

/// Defines the lifecycle states of an incidence report.
enum TicketStatus {
  abierto('abierto', 'Abierto / Sin Asignar'),
  asignadoTrabajador('asignado_trabajador', 'Asignado a Trabajador UDI'),
  asignadoServicio('asignado_servicio', 'Asignado a Servicio Social'),
  enProceso('en_proceso', 'En Atención'),
  cerrado('cerrado', 'Cerrado con Evidencia');

  const TicketStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get isClosed => this == TicketStatus.cerrado;

  static TicketStatus fromApi(String raw) {
    for (final s in TicketStatus.values) {
      if (s.apiValue == raw) return s;
    }
    return TicketStatus.abierto;
  }
}

/// Immutable domain model representing a UDI ESCOM ticket.
class TicketModel {
  /// Creates a [TicketModel].
  const TicketModel({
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
    this.isPendingOfflineSync = false,
    this.assignedAt,
    this.closedAt,
  });

  final String id;
  final String folio;
  final String? clientTempId;
  final TicketType type;
  final TicketStatus status;
  final String title;
  final String description;
  final String? laboratory;
  final String? equipmentCode;
  final bool institutionalEmailRequested;

  /// Photo of the problem attached when lifting the ticket.
  final String? problemPhotoBase64;

  /// Mandatory photo of the finished work attached when closing the ticket.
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
  final bool isPendingOfflineSync;
  final DateTime createdAt;
  final DateTime? assignedAt;
  final DateTime? closedAt;
  final DateTime updatedAt;

  /// Deserializes a [TicketModel] from JSON or SQLite map.
  factory TicketModel.fromJson(Map<String, dynamic> json) {
    return TicketModel(
      id: json['id'] as String? ?? '',
      folio: json['folio'] as String? ?? 'PENDIENTE-SYNC',
      clientTempId: json['clientTempId'] as String?,
      type: TicketType.fromApi(json['type'] as String? ?? 'mal_funcionamiento'),
      status: TicketStatus.fromApi(json['status'] as String? ?? 'abierto'),
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      laboratory: json['laboratory'] as String?,
      equipmentCode: json['equipmentCode'] as String?,
      institutionalEmailRequested:
          json['institutionalEmailRequested'] == true ||
              json['institutionalEmailRequested'] == 1,
      problemPhotoBase64: json['problemPhotoBase64'] as String?,
      resolutionPhotoBase64: json['resolutionPhotoBase64'] as String?,
      resolutionNotes: json['resolutionNotes'] as String?,
      createdById: json['createdById'] as String? ?? '',
      createdByName: json['createdByName'] as String? ?? '',
      createdByEmail: json['createdByEmail'] as String? ?? '',
      createdByBoleta: json['createdByBoleta'] as String? ?? '',
      assignedWorkerId: json['assignedWorkerId'] as String?,
      assignedWorkerName: json['assignedWorkerName'] as String?,
      assignedSocialServiceId: json['assignedSocialServiceId'] as String?,
      assignedSocialServiceName: json['assignedSocialServiceName'] as String?,
      closedById: json['closedById'] as String?,
      closedByName: json['closedByName'] as String?,
      closedByEmail: json['closedByEmail'] as String?,
      helpRequested:
          json['helpRequested'] == true || json['helpRequested'] == 1,
      helpRequestNotes: json['helpRequestNotes'] as String?,
      helpRequestedByName: json['helpRequestedByName'] as String?,
      createdOffline:
          json['createdOffline'] == true || json['createdOffline'] == 1,
      isPendingOfflineSync: json['isPendingOfflineSync'] == true ||
          json['isPendingOfflineSync'] == 1,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      assignedAt: json['assignedAt'] != null
          ? DateTime.tryParse(json['assignedAt'] as String)
          : null,
      closedAt: json['closedAt'] != null
          ? DateTime.tryParse(json['closedAt'] as String)
          : null,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  /// Serializes this [TicketModel] to a JSON map.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'folio': folio,
        'clientTempId': clientTempId,
        'type': type.apiValue,
        'status': status.apiValue,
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
        'isPendingOfflineSync': isPendingOfflineSync,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'assignedAt': assignedAt?.toUtc().toIso8601String(),
        'closedAt': closedAt?.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  /// Returns an updated copy of this [TicketModel].
  TicketModel copyWith({
    TicketStatus? status,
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
    bool? isPendingOfflineSync,
    DateTime? assignedAt,
    DateTime? closedAt,
    DateTime? updatedAt,
  }) {
    return TicketModel(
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
      isPendingOfflineSync: isPendingOfflineSync ?? this.isPendingOfflineSync,
      createdAt: createdAt,
      assignedAt: assignedAt ?? this.assignedAt,
      closedAt: closedAt ?? this.closedAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}
