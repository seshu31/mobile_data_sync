import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/report_model.dart';
import 'hive_service.dart';
import 'dart:developer';
import 'dart:async';

class DataSyncService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Continuous sync components
  static Timer? _periodicSyncTimer;
  static StreamSubscription<QuerySnapshot>? _firestoreListener;
  static bool _isContinuousSyncEnabled = false;
  static Duration _syncInterval = Duration(minutes: 5); // Default: 5 minutes
  
  // Sync status
  static DateTime? _lastAutoSyncTime;
  static bool _isAutoSyncing = false;

  // Enable continuous sync
  static void enableContinuousSync({Duration? syncInterval}) {
    if (_isContinuousSyncEnabled) return;
    
    _isContinuousSyncEnabled = true;
    if (syncInterval != null) _syncInterval = syncInterval;
    
    log("🔄 Enabling continuous sync every ${_syncInterval.inMinutes} minutes");
    
    // Start periodic sync
    _startPeriodicSync();
    
    // Start real-time listener
    _startRealTimeListener();
  }

  // Disable continuous sync
  static void disableContinuousSync() {
    if (!_isContinuousSyncEnabled) return;
    
    _isContinuousSyncEnabled = false;
    
    log("⏹️ Disabling continuous sync");
    
    // Stop periodic sync
    _stopPeriodicSync();
    
    // Stop real-time listener
    _stopRealTimeListener();
  }

  // Start periodic sync timer
  static void _startPeriodicSync() {
    _stopPeriodicSync(); // Clear existing timer
    
    _periodicSyncTimer = Timer.periodic(_syncInterval, (timer) async {
      if (!_isAutoSyncing) {
        log("🔄 Periodic sync triggered (every ${_syncInterval.inMinutes} minutes)");
        await _autoSync();
      }
    });
    
    log("⏰ Periodic sync timer started");
  }

  // Stop periodic sync timer
  static void _stopPeriodicSync() {
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = null;
    log("⏹️ Periodic sync timer stopped");
  }

  // Start Firestore real-time listener
  static void _startRealTimeListener() {
    _stopRealTimeListener(); // Clear existing listener
    
    _firestoreListener = _firestore
        .collection('reports')
        .snapshots()
        .listen(
      (snapshot) async {
        // Only auto-sync if continuous sync is enabled and not already syncing
        if (_isContinuousSyncEnabled && !_isAutoSyncing) {
          log("🔄 Firestore data change detected, triggering auto-sync");
          await _autoSync();
        }
      },
      onError: (error) {
        log("❌ Firestore listener error: $error");
      },
    );
    
    log("👂 Firestore real-time listener started");
  }

  // Stop Firestore real-time listener
  static void _stopRealTimeListener() {
    _firestoreListener?.cancel();
    _firestoreListener = null;
    log("⏹️ Firestore real-time listener stopped");
  }

  // Auto-sync method (used by continuous sync)
  static Future<void> _autoSync() async {
    if (_isAutoSyncing) return;
    
    _isAutoSyncing = true;
    _lastAutoSyncTime = DateTime.now();
    
    try {
      log("🤖 Auto-sync started");
      final result = await syncFromFirestore();
      
      if (result.success) {
        log("✅ Auto-sync completed successfully: ${result.reportsCount} reports");
      } else {
        log("❌ Auto-sync failed: ${result.errorMessage}");
      }
    } catch (e) {
      log("❌ Auto-sync error: $e");
    } finally {
      _isAutoSyncing = false;
    }
  }

  // Enhanced sync with delta change detection
  static Future<SyncResult> syncFromFirestore() async {
    final Stopwatch stopwatch = Stopwatch()..start();
    
    try {
      log("🔄 Starting delta sync from Firestore...");
      
      // Get local data for comparison
      final List<Report> localReports = HiveService.getAllReports();
      final Map<String, DateTime?> localLastModified = {
        for (var report in localReports) 
          report.id!: report.lastSynced
      };
      
      log("📱 Local data: ${localReports.length} reports");
      
      // Fetch data from Firestore with delta detection
      final QuerySnapshot snapshot = await _firestore
          .collection('reports')
          .get();

      final List<Report> reportsToUpdate = [];
      final List<Report> newReports = [];
      int unchangedCount = 0;
      int updatedCount = 0;
      int newCount = 0;
      
      for (var doc in snapshot.docs) {
        try {
          final report = Report.fromMap(doc.data() as Map<String, dynamic>, docId: doc.id);
          
          // Check if this report exists locally and if it's changed
          if (localLastModified.containsKey(report.id)) {
            // Existing report - check if it needs updating
            final localLastSync = localLastModified[report.id];
            if (localLastSync == null || report.lastSynced!.isAfter(localLastSync!)) {
              reportsToUpdate.add(report);
              updatedCount++;
            } else {
              unchangedCount++;
            }
          } else {
            // New report
            newReports.add(report);
            newCount++;
          }
        } catch (e) {
          log("⚠️ Error parsing document ${doc.id}: $e");
        }
      }
      
      // Combine reports that need updating
      final List<Report> reportsToSync = [...reportsToUpdate, ...newReports];
      
      log("📊 Delta analysis:");
      log("   - Unchanged: $unchangedCount reports");
      log("   - Updated: $updatedCount reports");
      log("   - New: $newCount reports");
      log("   - Total to sync: ${reportsToSync.length} reports");

      if (reportsToSync.isEmpty) {
        stopwatch.stop();
        log("✅ No changes detected - sync skipped");
        return SyncResult(
          success: true,
          reportsCount: 0,
          fetchDuration: stopwatch.elapsed,
          lastSyncTime: DateTime.now(),
          syncType: SyncType.noChanges,
          unchangedCount: unchangedCount,
          updatedCount: updatedCount,
          newCount: newCount,
        );
      }

      // Save only changed/new reports to Hive
      await HiveService.saveReports(reportsToSync);
      
      stopwatch.stop();
      
      log("💾 Saved ${reportsToSync.length} reports to Hive");
      log("🚀 Delta sync completed in ${stopwatch.elapsedMilliseconds} ms");
      
      return SyncResult(
        success: true,
        reportsCount: reportsToSync.length,
        fetchDuration: stopwatch.elapsed,
        lastSyncTime: DateTime.now(),
        syncType: SyncType.delta,
        unchangedCount: unchangedCount,
        updatedCount: updatedCount,
        newCount: newCount,
      );
      
    } catch (e) {
      stopwatch.stop();
      log("❌ Error syncing from Firestore: $e");
      
      return SyncResult(
        success: false,
        errorMessage: e.toString(),
        fetchDuration: stopwatch.elapsed,
        syncType: SyncType.error,
      );
    }
  }

  // Force full sync (clears local data and re-syncs everything)
  static Future<SyncResult> forceFullSync() async {
    final Stopwatch stopwatch = Stopwatch()..start();
    
    try {
      log("🔄 Starting FORCE FULL sync from Firestore...");
      
      // Clear all local data
      await HiveService.clearAllReports();
      log("🗑️ Cleared all local data");
      
      // Fetch all data from Firestore
      final QuerySnapshot snapshot = await _firestore
          .collection('reports')
          .get();

      final List<Report> reports = [];
      
      for (var doc in snapshot.docs) {
        try {
          final report = Report.fromMap(doc.data() as Map<String, dynamic>, docId: doc.id);
          reports.add(report);
        } catch (e) {
          log("⚠️ Error parsing document ${doc.id}: $e");
        }
      }

      log("✅ Fetched ${reports.length} reports from Firestore");

      // Save all reports to Hive
      await HiveService.saveReports(reports);
      
      stopwatch.stop();
      
      log("💾 Saved ${reports.length} reports to Hive");
      log("🚀 Force full sync completed in ${stopwatch.elapsedMilliseconds} ms");
      
      return SyncResult(
        success: true,
        reportsCount: reports.length,
        fetchDuration: stopwatch.elapsed,
        lastSyncTime: DateTime.now(),
        syncType: SyncType.full,
        unchangedCount: 0,
        updatedCount: 0,
        newCount: reports.length,
      );
      
    } catch (e) {
      stopwatch.stop();
      log("❌ Error in force full sync: $e");
      
      return SyncResult(
        success: false,
        errorMessage: e.toString(),
        fetchDuration: stopwatch.elapsed,
        syncType: SyncType.error,
      );
    }
  }

  // Get continuous sync status
  static ContinuousSyncStatus getContinuousSyncStatus() {
    return ContinuousSyncStatus(
      isEnabled: _isContinuousSyncEnabled,
      syncInterval: _syncInterval,
      lastAutoSyncTime: _lastAutoSyncTime,
      isAutoSyncing: _isAutoSyncing,
    );
  }

  // Update sync interval
  static void updateSyncInterval(Duration newInterval) {
    _syncInterval = newInterval;
    if (_isContinuousSyncEnabled) {
      _startPeriodicSync(); // Restart with new interval
    }
    log("⏰ Sync interval updated to ${newInterval.inMinutes} minutes");
  }

  // Get data from Hive (local storage)
  static List<Report> getLocalReports() {
    return HiveService.getAllReports();
  }

  // Check if local data exists
  static bool hasLocalData() {
    return HiveService.hasReports();
  }

  // Get last sync time
  static DateTime? getLastSyncTime() {
    return HiveService.getLastSyncTime();
  }

  // Get local data count
  static int getLocalDataCount() {
    return HiveService.getReportsCount();
  }

  // Clear local data
  static Future<void> clearLocalData() async {
    await HiveService.clearAllReports();
    log("🗑️ Local data cleared");
  }

  // Force refresh (clear local data and re-sync) - now uses forceFullSync
  static Future<SyncResult> forceRefresh() async {
    log("🔄 Force refreshing data...");
    return await forceFullSync();
  }

  // Cleanup resources
  static void dispose() {
    disableContinuousSync();
    log("🧹 DataSyncService disposed");
  }
}

// Enhanced result classes with delta sync information
class SyncResult {
  final bool success;
  final int? reportsCount;
  final String? errorMessage;
  final Duration fetchDuration;
  final DateTime? lastSyncTime;
  final SyncType syncType;
  final int? unchangedCount;
  final int? updatedCount;
  final int? newCount;

  SyncResult({
    required this.success,
    this.reportsCount,
    this.errorMessage,
    required this.fetchDuration,
    this.lastSyncTime,
    required this.syncType,
    this.unchangedCount,
    this.updatedCount,
    this.newCount,
  });

  @override
  String toString() {
    if (success) {
      final syncInfo = syncType == SyncType.delta 
          ? ' (${updatedCount} updated, ${newCount} new, ${unchangedCount} unchanged)'
          : syncType == SyncType.full 
              ? ' (full sync)'
              : ' (no changes)';
      
      return 'SyncResult(success: $success, reportsCount: $reportsCount, fetchDuration: ${fetchDuration.inMilliseconds}ms, type: $syncType$syncInfo)';
    } else {
      return 'SyncResult(success: $success, errorMessage: $errorMessage, fetchDuration: ${fetchDuration.inMilliseconds}ms, type: $syncType)';
    }
  }
}

// New enum for sync types
enum SyncType {
  delta,      // Only changed/new data
  full,       // All data (force refresh)
  noChanges,  // No changes detected
  error,      // Sync failed
}

// New class for continuous sync status
class ContinuousSyncStatus {
  final bool isEnabled;
  final Duration syncInterval;
  final DateTime? lastAutoSyncTime;
  final bool isAutoSyncing;

  ContinuousSyncStatus({
    required this.isEnabled,
    required this.syncInterval,
    this.lastAutoSyncTime,
    required this.isAutoSyncing,
  });

  @override
  String toString() {
    return 'ContinuousSyncStatus(enabled: $isEnabled, interval: ${syncInterval.inMinutes}min, lastAutoSync: $lastAutoSyncTime, autoSyncing: $isAutoSyncing)';
  }
}
