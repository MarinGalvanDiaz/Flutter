import 'ticket_model.dart';

/// Representa un reporte creado localmente cuando el dispositivo móvil no tiene
/// conexión a internet. Se persiste en la base de datos SQLite local (tabla
/// `pending_reports`) y se envía automáticamente en cuanto se restablece la conectividad.
class PendingReportModel {
  /// Crea una instancia de [PendingReportModel] con los datos mínimos del reporte
  /// en cola offline: [clientTempId], [type], [title], [description], datos del
  /// alumno creador ([createdById], [createdByName], [createdByEmail], [createdByBoleta]),
  /// marca temporal [createdAt] y campos opcionales ([laboratory], [equipmentCode],
  /// [problemPhotoBase64]).
  const PendingReportModel({
    required this.clientTempId,
    required this.type,
    required this.title,
    required this.description,
    required this.createdById,
    required this.createdByName,
    required this.createdByEmail,
    required this.createdByBoleta,
    required this.createdAt,
    this.laboratory,
    this.equipmentCode,
    this.problemPhotoBase64,
  });

  /// Clave única generada en el cliente (UUID/marca temporal) para garantizar idempotencia al subir el reporte.
  final String clientTempId;

  /// Categoría del reporte pendiente: [TicketType.malFuncionamiento] o [TicketType.perdidaCorreo].
  final TicketType type;

  final String title;
  final String description;
  final String? laboratory;
  final String? equipmentCode;
  final String? problemPhotoBase64;
  final String createdById;
  final String createdByName;
  final String createdByEmail;
  final String createdByBoleta;
  final DateTime createdAt;

  /// Convierte este reporte pendiente sin conexión en un [TicketModel] temporal
  /// de vista previa para que el alumno lo visualice de inmediato en su lista
  /// con el folio provisional `OFFLINE-XXXX` y la etiqueta de sincronización pendiente.
  TicketModel toPreviewTicket() {
    return TicketModel(
      id: clientTempId,
      folio: 'OFFLINE-${clientTempId.substring(clientTempId.length - 4)}',
      clientTempId: clientTempId,
      type: type,
      status: TicketStatus.abierto,
      title: title,
      description: description,
      laboratory: laboratory,
      equipmentCode: equipmentCode,
      institutionalEmailRequested: type == TicketType.perdidaCorreo,
      problemPhotoBase64: problemPhotoBase64,
      createdById: createdById,
      createdByName: createdByName,
      createdByEmail: createdByEmail,
      createdByBoleta: createdByBoleta,
      createdOffline: true,
      isPendingOfflineSync: true,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }

  /// Serializa este reporte pendiente a un mapa compatible con SQLite o sincronización REST.
  Map<String, dynamic> toMap() => <String, dynamic>{
        'clientTempId': clientTempId,
        'type': type.apiValue,
        'title': title,
        'description': description,
        'laboratory': laboratory,
        'equipmentCode': equipmentCode,
        'problemPhotoBase64': problemPhotoBase64,
        'createdById': createdById,
        'createdByName': createdByName,
        'createdByEmail': createdByEmail,
        'createdByBoleta': createdByBoleta,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  /// Deserializa un [PendingReportModel] a partir de una fila de SQLite o un mapa JSON [map].
  factory PendingReportModel.fromMap(Map<String, dynamic> map) {
    return PendingReportModel(
      clientTempId: map['clientTempId'] as String,
      type: TicketType.fromApi(map['type'] as String? ?? 'mal_funcionamiento'),
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      laboratory: map['laboratory'] as String?,
      equipmentCode: map['equipmentCode'] as String?,
      problemPhotoBase64: map['problemPhotoBase64'] as String?,
      createdById: map['createdById'] as String? ?? '',
      createdByName: map['createdByName'] as String? ?? '',
      createdByEmail: map['createdByEmail'] as String? ?? '',
      createdByBoleta: map['createdByBoleta'] as String? ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
