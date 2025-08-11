import 'package:hive/hive.dart';

part 'report_model.g.dart';

@HiveType(typeId: 0)
class Report extends HiveObject {
  @HiveField(0)
  String? id;

  @HiveField(1)
  String? reportTitle;

  @HiveField(2)
  String? releaseStatus;

  @HiveField(3)
  DateTime? reportDate;

  @HiveField(4)
  String? createdBy;

  @HiveField(5)
  DateTime? lastSynced;

  Report({
    this.id,
    this.reportTitle,
    this.releaseStatus,
    this.reportDate,
    this.createdBy,
    this.lastSynced,
  });

  factory Report.fromMap(Map<String, dynamic> map, {String? docId}) {
    DateTime? parseDate(dynamic dateValue) {
      if (dateValue == null) return null;
      if (dateValue is DateTime) return dateValue;
      if (dateValue is String) return DateTime.tryParse(dateValue);
      // Handle Firestore Timestamp if available
      try {
        if (dateValue.toString().contains('Timestamp')) {
          // This is a Firestore Timestamp, convert to DateTime
          final seconds = dateValue.millisecondsSinceEpoch / 1000;
          return DateTime.fromMillisecondsSinceEpoch((seconds * 1000).round());
        }
      } catch (e) {
        // Ignore parsing errors
      }
      return null;
    }

    return Report(
      id: docId ?? map['id'],
      reportTitle: map['reportTitle'],
      releaseStatus: map['releaseStatus'],
      reportDate: parseDate(map['reportDate']),
      createdBy: map['createdBy'],
      lastSynced: DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'reportTitle': reportTitle,
      'releaseStatus': releaseStatus,
      'reportDate': reportDate?.toIso8601String(),
      'createdBy': createdBy,
      'lastSynced': lastSynced?.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'Report(id: $id, reportTitle: $reportTitle, releaseStatus: $releaseStatus, reportDate: $reportDate, createdBy: $createdBy, lastSynced: $lastSynced)';
  }
}
