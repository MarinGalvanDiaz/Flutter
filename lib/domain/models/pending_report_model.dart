import 'ticket_model.dart';

/// Represents a report created locally when the mobile device has no internet
/// connectivity. Persisted in local SQLite (`pending_reports` table) and
/// automatically uploaded as soon as internet connectivity is restored.
class PendingReportModel {
  /// Creates a [PendingReportModel].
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

  /// Unique client-generated UUID/timestamp key for idempotency on upload.
  final String clientTempId;

  /// Either [TicketType.malFuncionamiento] or [TicketType.perdidaCorreo].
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

  /// Converts this pending offline report into a temporary [TicketModel] so the
  /// student sees it immediately in their ticket list with an "En cola offline" badge.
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

  /// Serializes this pending report for SQLite storage or REST batch sync.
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

  /// Deserializes a [PendingReportModel] from a SQLite row or JSON map.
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
