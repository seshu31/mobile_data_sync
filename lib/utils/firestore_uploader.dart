import 'package:cloud_firestore/cloud_firestore.dart';
import 'json_loader.dart';

Future<void> uploadReportsToFirestore() async {
  final firestore = FirebaseFirestore.instance;

  try {
    final List<dynamic> reports = await loadReportsJson();

    for (var report in reports) {
      // Convert top-level report to Map and remove nested collections
      final reportData = Map<String, dynamic>.from(report);
      final categories = List<dynamic>.from(reportData.remove('categories') ?? []);

      // Upload the report document
      DocumentReference reportRef = await firestore.collection('reports').add(reportData);

      // Handle categories as subcollection
      for (var category in categories) {
        final categoryData = Map<String, dynamic>.from(category);
        final documents = List<dynamic>.from(categoryData.remove('documents') ?? []);

        // Upload category document
        DocumentReference categoryRef = await reportRef.collection('categories').add(categoryData);

        // Handle documents as subcollection
        for (var doc in documents) {
          final documentData = Map<String, dynamic>.from(doc);
          await categoryRef.collection('documents').add(documentData);
        }
      }
    }

    print('✅ Upload successful!');
  } catch (e) {
    print('❌ Error uploading data: $e');
  }
}
