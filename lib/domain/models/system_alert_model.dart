/// Immutable domain model representing the global internet outage state
/// controlled by the Jefe de la UDI.
class SystemAlertModel {
  /// Creates a [SystemAlertModel].
  const SystemAlertModel({
    required this.internetOutageActive,
    required this.outageMessage,
    required this.updatedAt,
    this.updatedBy,
  });

  /// Whether the Jefe de la UDI has activated the global internet outage banner.
  final bool internetOutageActive;

  /// Message displayed to all ESCOM students to prevent duplicate network tickets.
  final String outageMessage;

  /// User ID of the Jefe de la UDI who last toggled the status.
  final String? updatedBy;

  /// Timestamp of the last update.
  final DateTime updatedAt;

  /// Default inactive alert state.
  factory SystemAlertModel.initial() => SystemAlertModel(
        internetOutageActive: false,
        outageMessage:
            'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya se encuentra trabajando en resolverla; por favor evita levantar reportes duplicados de red.',
        updatedAt: DateTime.now(),
      );

  /// Deserializes a [SystemAlertModel] from JSON.
  factory SystemAlertModel.fromJson(Map<String, dynamic> json) {
    return SystemAlertModel(
      internetOutageActive: json['internetOutageActive'] as bool? ?? false,
      outageMessage: json['outageMessage'] as String? ??
          'Existe una falla global en el servicio de internet de la ESCOM. Se trabaja en resolverla.',
      updatedBy: json['updatedBy'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  /// Serializes this [SystemAlertModel] to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'internetOutageActive': internetOutageActive,
        'outageMessage': outageMessage,
        'updatedBy': updatedBy,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  /// Returns a copy with updated properties.
  SystemAlertModel copyWith({
    bool? internetOutageActive,
    String? outageMessage,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    return SystemAlertModel(
      internetOutageActive: internetOutageActive ?? this.internetOutageActive,
      outageMessage: outageMessage ?? this.outageMessage,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}
