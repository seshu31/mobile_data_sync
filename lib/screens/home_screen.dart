import 'package:flutter/material.dart';
import 'dart:developer';
import '../models/report_model.dart';
import '../services/data_sync_service.dart';
import 'dart:async';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Report> reports = [];
  bool isLoading = false;
  bool isSyncing = false;
  Duration fetchDuration = Duration.zero;
  DateTime? lastSyncTime;
  String syncStatus = '';
  
  // Continuous sync status
  bool isContinuousSyncEnabled = false;
  Duration syncInterval = Duration(minutes: 5);
  DateTime? lastAutoSyncTime;
  bool isAutoSyncing = false;
  
  // Delta sync information
  int? unchangedCount;
  int? updatedCount;
  int? newCount;
  String? lastSyncType;

  @override
  void initState() {
    super.initState();
    _loadLocalData();
    _checkAndSyncData();
    _enableContinuousSync();
    _startContinuousSyncStatusUpdates();
  }

  @override
  void dispose() {
    // Cleanup continuous sync when screen is disposed
    DataSyncService.disableContinuousSync();
    super.dispose();
  }

  void _enableContinuousSync() {
    // Enable continuous sync with 5-minute interval
    DataSyncService.enableContinuousSync(syncInterval: Duration(minutes: 5));
    log("🚀 Continuous sync enabled on HomeScreen");
  }

  void _startContinuousSyncStatusUpdates() {
    // Update continuous sync status every second
    Timer.periodic(Duration(seconds: 1), (timer) {
      if (mounted) {
        final status = DataSyncService.getContinuousSyncStatus();
        setState(() {
          isContinuousSyncEnabled = status.isEnabled;
          syncInterval = status.syncInterval;
          lastAutoSyncTime = status.lastAutoSyncTime;
          isAutoSyncing = status.isAutoSyncing;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void _loadLocalData() {
    setState(() {
      reports = DataSyncService.getLocalReports();
      lastSyncTime = DataSyncService.getLastSyncTime();
      syncStatus = reports.isNotEmpty 
          ? '📱 Showing ${reports.length} reports from local storage'
          : '📱 No local data available';
    });
  }

  Future<void> _checkAndSyncData() async {
    // If no local data, sync from Firestore
    if (!DataSyncService.hasLocalData()) {
      await _syncData();
    } else {
      // Show last sync time
      setState(() {
        lastSyncTime = DataSyncService.getLastSyncTime();
      });
    }
  }

  Future<void> _syncData() async {
    setState(() {
      isSyncing = true;
      syncStatus = '🔄 Delta sync from Firestore...';
      // Clear previous delta info
      unchangedCount = null;
      updatedCount = null;
      newCount = null;
      lastSyncType = null;
    });

    try {
      final result = await DataSyncService.syncFromFirestore();
      
      if (result.success) {
        setState(() {
          reports = DataSyncService.getLocalReports();
          fetchDuration = result.fetchDuration;
          lastSyncTime = result.lastSyncTime;
          
          // Store delta sync information
          unchangedCount = result.unchangedCount;
          updatedCount = result.updatedCount;
          newCount = result.newCount;
          lastSyncType = result.syncType.toString().split('.').last;
          
          // Update status based on sync type
          switch (result.syncType) {
            case SyncType.delta:
              syncStatus = '✅ Delta sync: ${result.reportsCount} reports (${updatedCount} updated, ${newCount} new) in ${result.fetchDuration.inMilliseconds}ms';
              break;
            case SyncType.full:
              syncStatus = '✅ Full sync: ${result.reportsCount} reports in ${result.fetchDuration.inMilliseconds}ms';
              break;
            case SyncType.noChanges:
              syncStatus = '✅ No changes detected - sync skipped';
              break;
            default:
              syncStatus = '✅ Sync completed: ${result.reportsCount} reports in ${result.fetchDuration.inMilliseconds}ms';
          }
        });
        log("✅ Delta sync completed successfully");
      } else {
        setState(() {
          syncStatus = '❌ Delta sync failed: ${result.errorMessage}';
        });
        log("❌ Delta sync failed: ${result.errorMessage}");
      }
    } catch (e) {
      setState(() {
        syncStatus = '❌ Delta sync error: $e';
      });
      log("❌ Delta sync error: $e");
    } finally {
      setState(() {
        isSyncing = false;
      });
    }
  }

  Future<void> _forceFullSync() async {
    setState(() {
      isSyncing = true;
      syncStatus = '🔄 Force full sync from Firestore...';
      // Clear previous delta info
      unchangedCount = null;
      updatedCount = null;
      newCount = null;
      lastSyncType = null;
    });

    try {
      final result = await DataSyncService.forceFullSync();
      
      if (result.success) {
        setState(() {
          reports = DataSyncService.getLocalReports();
          fetchDuration = result.fetchDuration;
          lastSyncTime = result.lastSyncTime;
          
          // Store full sync information
          unchangedCount = result.unchangedCount;
          updatedCount = result.updatedCount;
          newCount = result.newCount;
          lastSyncType = result.syncType.toString().split('.').last;
          
          syncStatus = '✅ Force full sync: ${result.reportsCount} reports in ${result.fetchDuration.inMilliseconds}ms';
        });
        log("✅ Force full sync completed successfully");
      } else {
        setState(() {
          syncStatus = '❌ Force full sync failed: ${result.errorMessage}';
        });
        log("❌ Force full sync failed: ${result.errorMessage}");
      }
    } catch (e) {
      setState(() {
        syncStatus = '❌ Force full sync error: $e';
      });
      log("❌ Force full sync error: $e");
    } finally {
      setState(() {
        isSyncing = false;
      });
    }
  }

  Widget _buildReportCard(Report report) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      child: ListTile(
        title: Text(report.reportTitle ?? 'No Title'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Status: ${report.releaseStatus ?? 'Unknown'}"),
            Text("Date: ${report.reportDate?.toString().substring(0, 10) ?? 'No Date'}"),
            Text("Created By: ${report.createdBy ?? 'Unknown'}"),
            if (report.lastSynced != null)
              Text("Synced: ${report.lastSynced!.toString().substring(0, 19)}"),
          ],
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
      ),
    );
  }

  Widget _buildDeltaSyncInfo() {
    if (lastSyncType == null) return const SizedBox.shrink();
    
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info, color: Colors.blue[600]),
                const SizedBox(width: 8),
                Text(
                  'Last Sync Details',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Sync Type
            Row(
              children: [
                Icon(Icons.sync, size: 16, color: Colors.blue),
                const SizedBox(width: 8),
                Text('Type: ${lastSyncType!.toUpperCase()}'),
              ],
            ),
            
            // Delta Information
            if (lastSyncType == 'delta' && updatedCount != null && newCount != null && unchangedCount != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.update, size: 16, color: Colors.orange),
                  const SizedBox(width: 8),
                  Text('Updated: $updatedCount reports'),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.add, size: 16, color: Colors.green),
                  const SizedBox(width: 8),
                  Text('New: $newCount reports'),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.check_circle, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text('Unchanged: $unchangedCount reports'),
                ],
              ),
            ],
            
            // Full Sync Information
            if (lastSyncType == 'full' && newCount != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.refresh, size: 16, color: Colors.purple),
                  const SizedBox(width: 8),
                  Text('Total synced: $newCount reports'),
                ],
              ),
            ],
            
            // No Changes Information
            if (lastSyncType == 'noChanges' && unchangedCount != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.check_circle, size: 16, color: Colors.green),
                  const SizedBox(width: 8),
                  Text('All $unchangedCount reports are up to date'),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildContinuousSyncStatus() {
    return Card(
      margin: const EdgeInsets.all(12),
      color: isContinuousSyncEnabled ? Colors.green[50] : Colors.orange[50],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isContinuousSyncEnabled ? Icons.sync : Icons.sync_disabled,
                  color: isContinuousSyncEnabled ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Text(
                  'Continuous Sync Status',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Sync Status
            Row(
              children: [
                Icon(
                  isContinuousSyncEnabled ? Icons.check_circle : Icons.cancel,
                  color: isContinuousSyncEnabled ? Colors.green : Colors.red,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  isContinuousSyncEnabled ? 'Enabled' : 'Disabled',
                  style: TextStyle(
                    color: isContinuousSyncEnabled ? Colors.green : Colors.red,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            
            // Sync Interval
            if (isContinuousSyncEnabled) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.timer, size: 16, color: Colors.blue),
                  const SizedBox(width: 8),
                  Text('Interval: ${syncInterval.inMinutes} minutes'),
                ],
              ),
            ],
            
            // Last Auto Sync
            if (lastAutoSyncTime != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.access_time, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text('Last auto-sync: ${lastAutoSyncTime!.toString().substring(11, 19)}'),
                ],
              ),
            ],
            
            // Auto-sync indicator
            if (isAutoSyncing) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text('Auto-syncing...', style: TextStyle(color: Colors.blue)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Reports (Delta Sync)"),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: isSyncing ? null : _syncData,
            tooltip: 'Delta sync from Firestore',
          ),
          // IconButton(
          //   icon: const Icon(Icons.refresh),
          //   onPressed: isSyncing ? null : _forceFullSync,
          //   tooltip: 'Force full sync (refresh all data)',
          // ),
        ],
      ),
      body: Column(
        children: [
          // Continuous Sync Status
          // _buildContinuousSyncStatus(),
          
          // Delta Sync Information
          // _buildDeltaSyncInfo(),
          
          // Status bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12.0),
            color: Colors.grey[100],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  syncStatus,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                if (lastSyncTime != null)
                  Text(
                    "Last sync: ${lastSyncTime!.toString().substring(0, 19)}",
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                if (reports.isNotEmpty)
                  Text(
                    "Local storage: ${reports.length} reports",
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
              ],
            ),
          ),
          
          // Reports list
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : isSyncing
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text("Syncing data..."),
                          ],
                        ),
                      )
                    : reports.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.inbox_outlined, size: 64, color: Colors.grey),
                                SizedBox(height: 16),
                                Text("No reports found"),
                                Text("Pull to sync from Firestore", style: TextStyle(color: Colors.grey)),
                              ],
                            ),
                          )
                        : ListView.builder(
                            itemCount: reports.length,
                            itemBuilder: (context, index) {
                              return _buildReportCard(reports[index]);
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
