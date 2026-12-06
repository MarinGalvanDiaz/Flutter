/// Immutable domain model representing the global internet outage state and
/// designated social service hours registrar controlled by the Jefe de la UDI.
class SystemAlertModel {
  /// Creates a [SystemAlertModel].
  const SystemAlertModel({
    required this.internetOutageActive,
    required this.outageMessage,
    required this.updatedAt,
    this.updatedBy,
    this.designatedHoursWorkerId = 'usr_trab_1',
    this.designatedHoursWorkerName = 'Ing. Carlos Méndez (Trabajador UDI)',
  });

  /// Whether the Jefe de la UDI has activated the global internet outage banner.
  final bool internetOutageActive;

  /// Message displayed to all ESCOM students to prevent duplicate network tickets.
  final String outageMessage;

  /// User ID of the Jefe de la UDI who last toggled the status.
  final String? updatedBy;

  /// User ID of the single UDI worker authorized by the Jefe to register social service hours.
  final String? designatedHoursWorkerId;

  /// Display name of the designated UDI worker for social service hours.
  final String? designatedHoursWorkerName;

  /// Timestamp of the last update.
  final DateTime updatedAt;

  /// Default inactive alert state.
  factory SystemAlertModel.initial() => SystemAlertModel(
        internetOutageActive: false,
        outageMessage:
            'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya se encuentra trabajando en resolverla; por favor evita levantar reportes duplicados de red.',
        designatedHoursWorkerId: 'usr_trab_1',
        designatedHoursWorkerName: 'Ing. Carlos Méndez (Trabajador UDI)',
        updatedAt: DateTime.now(),
      );

  /// Deserializes a [SystemAlertModel] from JSON.
  factory SystemAlertModel.fromJson(Map<String, dynamic> json) {
    return SystemAlertModel(
      internetOutageActive: json['internetOutageActive'] as bool? ?? false,
      outageMessage: json['outageMessage'] as String? ??
          'Existe una falla global en el servicio de internet de la ESCOM. Se trabaja en resolverla.',
      updatedBy: json['updatedBy'] as String?,
      designatedHoursWorkerId:
          json['designatedHoursWorkerId'] as String? ?? 'usr_trab_1',
      designatedHoursWorkerName: json['designatedHoursWorkerName'] as String? ??
          'Ing. Carlos Méndez (Trabajador UDI)',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  /// Serializes this [SystemAlertModel] to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'internetOutageActive': internetOutageActive,
        'outageMessage': outageMessage,
        'updatedBy': updatedBy,
        'designatedHoursWorkerId': designatedHoursWorkerId,
        'designatedHoursWorkerName': designatedHoursWorkerName,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  /// Returns a copy with updated properties.
  SystemAlertModel copyWith({
    bool? internetOutageActive,
    String? outageMessage,
    String? updatedBy,
    String? designatedHoursWorkerId,
    String? designatedHoursWorkerName,
    DateTime? updatedAt,
  }) {
    return SystemAlertModel(
      internetOutageActive: internetOutageActive ?? this.internetOutageActive,
      outageMessage: outageMessage ?? this.outageMessage,
      updatedBy: updatedBy ?? this.updatedBy,
      designatedHoursWorkerId:
          designatedHoursWorkerId ?? this.designatedHoursWorkerId,
      designatedHoursWorkerName:
          designatedHoursWorkerName ?? this.designatedHoursWorkerName,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}
