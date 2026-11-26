/// Domain model for social service hours registered by a UDI worker.
class SocialServiceHourModel {
  /// Creates a [SocialServiceHourModel].
  const SocialServiceHourModel({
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

  factory SocialServiceHourModel.fromJson(Map<String, dynamic> json) {
    return SocialServiceHourModel(
      id: json['id'] as String? ?? '',
      studentId: json['studentId'] as String? ?? '',
      studentName: json['studentName'] as String? ?? '',
      studentBoleta: json['studentBoleta'] as String? ?? '',
      recordedById: json['recordedById'] as String? ?? '',
      recordedByName: json['recordedByName'] as String? ?? '',
      hours: (json['hours'] as num?)?.toDouble() ?? 0.0,
      activityDescription: json['activityDescription'] as String? ?? '',
      workDate: DateTime.tryParse(json['workDate'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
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

/// Domain model representing the real-time occupancy state of an ESCOM laboratory.
class LaboratoryStatusModel {
  /// Creates a [LaboratoryStatusModel].
  const LaboratoryStatusModel({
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

  factory LaboratoryStatusModel.fromJson(Map<String, dynamic> json) {
    return LaboratoryStatusModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      isOccupied: json['isOccupied'] as bool? ?? false,
      occupiedByGroup: json['occupiedByGroup'] as String?,
      subjectOrReason: json['subjectOrReason'] as String?,
      updatedByName: json['updatedByName'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  LaboratoryStatusModel copyWith({
    bool? isOccupied,
    String? occupiedByGroup,
    String? subjectOrReason,
    String? updatedByName,
    DateTime? updatedAt,
  }) {
    return LaboratoryStatusModel(
      id: id,
      name: name,
      isOccupied: isOccupied ?? this.isOccupied,
      occupiedByGroup: occupiedByGroup ?? this.occupiedByGroup,
      subjectOrReason: subjectOrReason ?? this.subjectOrReason,
      updatedByName: updatedByName ?? this.updatedByName,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}
