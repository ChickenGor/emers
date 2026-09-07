import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/common_widgets.dart';

class PreviousReportsPage extends StatefulWidget {
  const PreviousReportsPage({super.key});

  @override
  State<PreviousReportsPage> createState() => _PreviousReportsPageState();
}

class _PreviousReportsPageState extends State<PreviousReportsPage> {
  List<dynamic> _reports = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    final prefs = await SharedPreferences.getInstance();
    final String? reportsJson = prefs.getString('emergency_reports');
    if (reportsJson != null) {
      setState(() {
        _reports = json.decode(reportsJson);
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Previous Report",
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.tune_rounded)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.red))
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
              child: MainCard(
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.all(0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(24, 24, 24, 0),
                      child: SectionHeader(title: "Submitted Reports", padding: EdgeInsets.zero),
                    ),
                    const SizedBox(height: 16),
                    if (_reports.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 40, bottom: 40),
                        child: Center(child: Text("No reports found")),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: _reports.map((report) {
                            final date = DateTime.parse(report['timestamp']);
                            final dateStr = "${date.day}/${date.month} ${date.hour}:${date.minute}";
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GestureDetector(
                                onTap: () => _showReportDetails(context, report),
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF2C2C2C) : Colors.grey[100],
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.medical_information_outlined, color: Colors.red, size: 20),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              report['type'],
                                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                                            ),
                                            Text(
                                              report['address'],
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.grey, fontSize: 11),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        dateStr,
                                        style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }

  void _showReportDetails(BuildContext context, Map<String, dynamic> report) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final date = DateTime.parse(report['timestamp']);
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: EdgeInsets.zero,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 140,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: const Icon(Icons.emergency_share_outlined, size: 60, color: Colors.red),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  ReportDetailRow(label: "Emergency Type", value: report['type']),
                  const SizedBox(height: 16),
                  ReportDetailRow(label: "Location", value: report['address']),
                  const SizedBox(height: 16),
                  ReportDetailRow(label: "Coordinates", value: "${report['lat']}, ${report['lng']}"),
                  const SizedBox(height: 16),
                  ReportDetailRow(label: "Timestamp", value: date.toString()),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("CLOSE", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
