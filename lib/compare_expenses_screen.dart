import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';

class CompareExpensesScreen extends StatefulWidget {
  const CompareExpensesScreen({super.key});

  @override
  State<CompareExpensesScreen> createState() => _CompareExpensesScreenState();
}

class _CompareExpensesScreenState extends State<CompareExpensesScreen> {
  Map<String, double> currentData = {};
  Map<String, double> selectedData = {};
  List<Map<String, DateTime>> _cycleOptions = [];
  int _selectedOffset = 1; // 1 cycle ago by default
  bool loading = true;
  late DateTime currentStart, currentEnd;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final groupId = userDoc.data()?['activeGroupId'];
    if (groupId == null) return;

    final groupSettingsDoc = await FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('settings')
        .doc('config')
        .get();
    final int cycleStartDay = groupSettingsDoc.data()?['cycleStartDay'] ?? 1;

    // Determine current cycle range
    final now = DateTime.now();
    currentStart = now.day >= cycleStartDay
        ? DateTime(now.year, now.month, cycleStartDay)
        : DateTime(now.year, now.month - 1, cycleStartDay);
    currentEnd = DateTime(currentStart.year, currentStart.month + 1, cycleStartDay);

    // Build cycle options list
    _cycleOptions = List.generate(6, (i) {
      final start = DateTime(currentStart.year, currentStart.month - (i + 1), cycleStartDay);
      final end = DateTime(start.year, start.month + 1, cycleStartDay);
      return {'start': start, 'end': end};
    });

    await _loadDataForSelectedOffset(groupId);
  }

  Future<void> _loadDataForSelectedOffset(String groupId) async {
    setState(() => loading = true);

    final expensesRef = FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('expenses');

    // Current cycle
    final currentSnap = await expensesRef
        .where('date', isGreaterThanOrEqualTo: currentStart)
        .where('date', isLessThan: currentEnd)
        .get();
    currentData = _aggregateByCategory(currentSnap.docs);

    // Selected comparison cycle
    final selectedStart = _cycleOptions[_selectedOffset - 1]['start']!;
    final selectedEnd = _cycleOptions[_selectedOffset - 1]['end']!;
    final selectedSnap = await expensesRef
        .where('date', isGreaterThanOrEqualTo: selectedStart)
        .where('date', isLessThan: selectedEnd)
        .get();
    selectedData = _aggregateByCategory(selectedSnap.docs);

    setState(() => loading = false);
  }

  Map<String, double> _aggregateByCategory(List<QueryDocumentSnapshot> docs) {
    final Map<String, double> data = {};
    for (var doc in docs) {
      final category = doc['category'];
      final amount = (doc['amount'] as num).toDouble();
      data[category] = (data[category] ?? 0) + amount;
    }
    return data;
  }

  List<PieChartSectionData> _buildChartSections(Map<String, double> data) {
    final total = data.values.fold(0.0, (a, b) => a + b);
    return data.entries.map((entry) {
      final value = entry.value;
      final percentage = total > 0 ? ((value / total) * 100).toStringAsFixed(1) : '0';
      return PieChartSectionData(
        title: '${entry.key}\n$percentage%',
        value: value,
        radius: 60,
        titleStyle: const TextStyle(fontSize: 12, color: Colors.white),
      );
    }).toList();
  }

  String _formatLabel(DateTime start, DateTime end) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${start.day} ${months[start.month]} ${start.year} → ${end.day} ${months[end.month]} ${end.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Compare Expenses')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              'Current Cycle',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sections: _buildChartSections(currentData),
                  centerSpaceRadius: 40,
                  sectionsSpace: 2,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Compare With:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                DropdownButton<int>(
                  value: _selectedOffset,
                  items: List.generate(_cycleOptions.length, (i) {
                    final start = _cycleOptions[i]['start']!;
                    final end = _cycleOptions[i]['end']!;
                    return DropdownMenuItem(
                      value: i + 1,
                      child: Text(_formatLabel(start, end)),
                    );
                  }),
                  onChanged: (val) async {
                    if (val != null) {
                      _selectedOffset = val;
                      final user = FirebaseAuth.instance.currentUser;
                      final userDoc = await FirebaseFirestore.instance
                          .collection('users')
                          .doc(user!.uid)
                          .get();
                      final groupId = userDoc.data()?['activeGroupId'];
                      if (groupId != null) {
                        await _loadDataForSelectedOffset(groupId);
                      }
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sections: _buildChartSections(selectedData),
                  centerSpaceRadius: 40,
                  sectionsSpace: 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
