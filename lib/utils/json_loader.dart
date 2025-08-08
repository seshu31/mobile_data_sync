import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

Future<List<dynamic>> loadReportsJson() async {
  final String jsonString = await rootBundle.loadString('lib/assets/reports.json');
  final List<dynamic> jsonData = jsonDecode(jsonString);
  return jsonData;
}
