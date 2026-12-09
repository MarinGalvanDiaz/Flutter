/// Catálogo oficial de la ESCOM: 12 laboratorios, 37 PCs por laboratorio (más proyector y A/C),
/// 9 bloques oficiales de 1.5 horas ("Hora ESCOM") y la meta de 480 horas de Servicio Social IPN.
class EscomCatalog {
  const EscomCatalog._();

  /// Total de horas requeridas para concluir el Servicio Social en el IPN.
  static const double targetSocialServiceHours = 480.0;

  /// Cantidad estándar de computadoras por laboratorio en la ESCOM.
  static const int pcsPerLaboratory = 37;

  /// URL oficial de diagnóstico de velocidad de red en la ESCOM.
  static const String speedtestUrl = 'https://udi.escom.ipn.mx/speedtest';

  /// Los 12 laboratorios oficiales de la ESCOM (`clave` -> `clave: Nombre completo`).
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

  /// Lista ordenada con las etiquetas completas de los laboratorios (`1104: Laboratorio de Redes`, ...).
  static List<String> get laboratoryLabels => laboratories.values.toList();

  /// Lista ordenada con las claves numéricas de los laboratorios (`1104` .. `4013`).
  static List<String> get laboratoryCodes => laboratories.keys.toList();

  /// Bloques oficiales de clase de 1.5 horas en la ESCOM ("Hora ESCOM").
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

  /// Formatea un número de computadora [number] (1..37) al código canónico `PC-XX`.
  static String pcCode(int number) =>
      'PC-${number.clamp(1, pcsPerLaboratory).toString().padLeft(2, '0')}';

  /// Formatea un objeto [DateTime] [date] con el patrón `YYYY-MM-DD`.
  static String formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

/// Modelo de dominio para un registro de horas de servicio social calculado a partir
/// de las marcas de tiempo de entrada y salida.
class SocialServiceHourModel {
  /// Crea una instancia de [SocialServiceHourModel] con los datos del alumno
  /// ([studentId], [studentName], [studentBoleta]), quien registró el turno
  /// ([recordedById], [recordedByName]), horario ([checkIn], [checkOut], [hours],
  /// [workDate]) y una descripción opcional de la actividad ([activityDescription]).
  const SocialServiceHourModel({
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

  /// Calcula las horas decimales transcurridas entre [checkIn] y [checkOut] redondeadas a 2 decimales.
  /// Devuelve `0.0` si [checkOut] no es posterior a [checkIn].
  static double calculateHours(DateTime checkIn, DateTime checkOut) {
    final minutes = checkOut.difference(checkIn).inMinutes;
    if (minutes <= 0) return 0.0;
    return double.parse((minutes / 60.0).toStringAsFixed(2));
  }

  factory SocialServiceHourModel.fromJson(Map<String, dynamic> json) {
    final workDate =
        DateTime.tryParse(json['workDate'] as String? ?? '')?.toLocal() ??
            DateTime.now();
    final parsedHours = (json['hours'] as num?)?.toDouble() ?? 0.0;
    final checkIn =
        DateTime.tryParse(json['checkIn'] as String? ?? '')?.toLocal() ??
            workDate;
    final checkOut =
        DateTime.tryParse(json['checkOut'] as String? ?? '')?.toLocal() ??
            checkIn.add(Duration(minutes: (parsedHours * 60).round()));

    return SocialServiceHourModel(
      id: json['id'] as String? ?? '',
      studentId: json['studentId'] as String? ?? '',
      studentName: json['studentName'] as String? ?? '',
      studentBoleta: json['studentBoleta'] as String? ?? '',
      recordedById: json['recordedById'] as String? ?? '',
      recordedByName: json['recordedByName'] as String? ?? '',
      checkIn: checkIn,
      checkOut: checkOut,
      hours: parsedHours,
      activityDescription: json['activityDescription'] as String? ?? '',
      workDate: workDate,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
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

/// Fila de resumen para la tabla de alumnos de Servicio Social mostrada al Jefe de la UDI
/// y al trabajador designado para el registro de horas.
class SocialServiceStudentSummaryModel {
  /// Crea una instancia de [SocialServiceStudentSummaryModel] con el acumulado de
  /// horas ([totalHours]), horas restantes ([remainingHours]), estado de cumplimiento
  /// ([isCompleted]) y número de registros ([recordsCount]) del alumno.
  const SocialServiceStudentSummaryModel({
    required this.studentId,
    required this.fullName,
    required this.identifier,
    required this.email,
    required this.totalHours,
    required this.remainingHours,
    required this.isCompleted,
    required this.recordsCount,
  });

  final String studentId;
  final String fullName;
  final String identifier;
  final String email;
  final double totalHours;
  final double remainingHours;
  final bool isCompleted;
  final int recordsCount;

  factory SocialServiceStudentSummaryModel.fromJson(Map<String, dynamic> json) {
    final total = (json['totalHours'] as num?)?.toDouble() ?? 0.0;
    final remaining = (json['remainingHours'] as num?)?.toDouble() ??
        (EscomCatalog.targetSocialServiceHours - total)
            .clamp(0.0, EscomCatalog.targetSocialServiceHours);
    return SocialServiceStudentSummaryModel(
      studentId: json['studentId'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      identifier: json['identifier'] as String? ?? '',
      email: json['email'] as String? ?? '',
      totalHours: total,
      remainingHours: remaining,
      isCompleted: json['isCompleted'] as bool? ??
          (total >= EscomCatalog.targetSocialServiceHours),
      recordsCount: (json['recordsCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Representa la ocupación dicotómica (Ocupado / Libre) de un laboratorio de la ESCOM
/// para una fecha (`YYYY-MM-DD`) y un bloque de Hora ESCOM específicos.
class LaboratorySlotOccupancyModel {
  /// Crea una instancia de [LaboratorySlotOccupancyModel] indicando si el bloque
  /// [hourSlot] del laboratorio [labCode] en la fecha [recordDate] está ocupado ([isOccupied]).
  const LaboratorySlotOccupancyModel({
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

  factory LaboratorySlotOccupancyModel.fromJson(Map<String, dynamic> json) {
    return LaboratorySlotOccupancyModel(
      id: json['id'] as String? ?? '',
      labCode: json['labCode'] as String? ?? '',
      labName: json['labName'] as String? ?? '',
      recordDate: json['recordDate'] as String? ?? '',
      hourSlot: json['hourSlot'] as String? ?? '',
      isOccupied: json['isOccupied'] as bool? ?? false,
      updatedByName: json['updatedByName'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
