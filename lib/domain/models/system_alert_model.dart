/// Modelo de dominio inmutable que representa el estado global de falla de internet
/// y el trabajador de la UDI designado para registrar horas de servicio social,
/// ambos controlados por el Jefe de la UDI.
class SystemAlertModel {
  /// Crea una instancia de [SystemAlertModel] indicando si la alerta global está
  /// activa ([internetOutageActive]), el mensaje visible ([outageMessage]), la fecha
  /// de actualización ([updatedAt]) y los datos opcionales del responsable ([updatedBy],
  /// [designatedHoursWorkerId], [designatedHoursWorkerName]).
  const SystemAlertModel({
    required this.internetOutageActive,
    required this.outageMessage,
    required this.updatedAt,
    this.updatedBy,
    this.designatedHoursWorkerId = 'usr_trab_1',
    this.designatedHoursWorkerName = 'Ing. Carlos Méndez (Trabajador UDI)',
  });

  /// Indica si el Jefe de la UDI activó el aviso global de falla en el servicio de internet.
  final bool internetOutageActive;

  /// Mensaje informativo mostrado a todos los alumnos de la ESCOM para evitar reportes duplicados de red.
  final String outageMessage;

  /// Identificador del Jefe de la UDI que realizó la última modificación del estado.
  final String? updatedBy;

  /// Identificador del único trabajador de la UDI autorizado por el Jefe para registrar horas de servicio social.
  final String? designatedHoursWorkerId;

  /// Nombre visible del trabajador de la UDI designado para el registro de horas de servicio social.
  final String? designatedHoursWorkerName;

  /// Marca de tiempo de la última actualización registrada.
  final DateTime updatedAt;

  /// Estado inicial predeterminado con la alerta global de falla inactiva.
  factory SystemAlertModel.initial() => SystemAlertModel(
        internetOutageActive: false,
        outageMessage:
            'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya se encuentra trabajando en resolverla; por favor evita levantar reportes duplicados de red.',
        designatedHoursWorkerId: 'usr_trab_1',
        designatedHoursWorkerName: 'Ing. Carlos Méndez (Trabajador UDI)',
        updatedAt: DateTime.now(),
      );

  /// Deserializa una instancia de [SystemAlertModel] a partir de un mapa [json].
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

  /// Serializa esta instancia de [SystemAlertModel] a formato JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'internetOutageActive': internetOutageActive,
        'outageMessage': outageMessage,
        'updatedBy': updatedBy,
        'designatedHoursWorkerId': designatedHoursWorkerId,
        'designatedHoursWorkerName': designatedHoursWorkerName,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  /// Devuelve una copia de este modelo con las propiedades modificadas que se especifiquen.
  /// Si no se proporciona [updatedAt], asigna la fecha y hora actual.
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
