import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:developer';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> reports = [];
  bool isLoading = false;
  Duration fetchDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    fetchReports();
  }

  Future<void> fetchReports() async {
    setState(() {
      isLoading = true;
    });

    final Stopwatch stopwatch = Stopwatch()..start();
    try {
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('reports')
          .get();

      final data = snapshot.docs.map((doc) {
        return doc.data() as Map<String, dynamic>;
      }).toList();

      stopwatch.stop();
      log("✅ Fetched ${data.length} reports in ${stopwatch.elapsedMilliseconds} ms");

      setState(() {
        reports = data;
        fetchDuration = stopwatch.elapsed;
        isLoading = false;
      });
    } catch (e) {
      stopwatch.stop();
      log("❌ Error fetching reports: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  Widget _buildReportCard(Map<String, dynamic> report) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      child: ListTile(
        title: Text(report['reportTitle'] ?? 'No Title'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Status: ${report['releaseStatus']}"),
            Text("Date: ${report['reportDate']?.toString().substring(0, 10)}"),
            Text("Created By: ${report['createdBy']}"),
          ],
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Reports"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: fetchReports,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : reports.isEmpty
              ? const Center(child: Text("No reports found"))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Text(
                        "⏱️ Data fetched in ${fetchDuration.inMilliseconds} ms",
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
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
