import 'package:hive_flutter/hive_flutter.dart';
import '../models/report_model.dart';

class HiveService {
  static const String _reportsBoxName = 'reports';
  static Box<Report>? _reportsBox;

  static Future<void> initialize() async {
    await Hive.initFlutter();
    Hive.registerAdapter(ReportAdapter());
    _reportsBox = await Hive.openBox<Report>(_reportsBoxName);
  }

  static Box<Report> get reportsBox {
    if (_reportsBox == null) {
      throw Exception('HiveService not initialized. Call initialize() first.');
    }
    return _reportsBox!;
  }

  // Save a single report
  static Future<void> saveReport(Report report) async {
    await reportsBox.put(report.id, report);
  }

  // Save multiple reports
  static Future<void> saveReports(List<Report> reports) async {
    final Map<String, Report> reportsMap = {
      for (var report in reports) report.id!: report
    };
    await reportsBox.putAll(reportsMap);
  }

  // Get all reports
  static List<Report> getAllReports() {
    return reportsBox.values.toList();
  }

  // Get a specific report by ID
  static Report? getReport(String id) {
    return reportsBox.get(id);
  }

  // Delete a report
  static Future<void> deleteReport(String id) async {
    await reportsBox.delete(id);
  }

  // Clear all reports
  static Future<void> clearAllReports() async {
    await reportsBox.clear();
  }

  // Get reports count
  static int getReportsCount() {
    return reportsBox.length;
  }

  // Check if reports exist
  static bool hasReports() {
    return reportsBox.isNotEmpty;
  }

  // Get last sync time
  static DateTime? getLastSyncTime() {
    if (reportsBox.isEmpty) return null;
    
    final reports = reportsBox.values.toList();
    if (reports.isEmpty) return null;
    
    reports.sort((a, b) => (b.lastSynced ?? DateTime(1900)).compareTo(a.lastSynced ?? DateTime(1900)));
    return reports.first.lastSynced;
  }

  // Close the box
  static Future<void> close() async {
    await _reportsBox?.close();
  }
}
