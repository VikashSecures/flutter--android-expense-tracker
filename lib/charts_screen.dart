import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'dart:async';

class ChartsScreen extends StatefulWidget {
  const ChartsScreen({super.key});

  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends State<ChartsScreen> {
  Map<String, double> categoryTotals = {};
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadChartData();
  }

  Future<void> _loadChartData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc =
    await FirebaseFirestore.instance.collection('users').doc(user.uid).get();

    final int cycleStartDay = userDoc.data()?['cycleStartDay'] ?? 1;

    final DateTime now = DateTime.now();
    final DateTime startDate = now.day >= cycleStartDay
        ? DateTime(now.year, now.month, cycleStartDay)
        : DateTime(now.year, now.month - 1, cycleStartDay);

    final DateTime endDate = DateTime(startDate.year, startDate.month + 1, cycleStartDay);

    final expensesQuery = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('expenses')
        .where('date', isGreaterThanOrEqualTo: startDate)
        .where('date', isLessThan: endDate)
        .get();

    final Map<String, double> totals = {};
    for (var doc in expensesQuery.docs) {
      final data = doc.data();
      final category = data['category'] ?? 'Other';
      final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;

      totals[category] = (totals[category] ?? 0.0) + amount;
    }

    setState(() {
      categoryTotals = totals;
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = categoryTotals.values.fold(0.0, (a, b) => a + b);

    return Scaffold(
      appBar: AppBar(title: const Text('Expense Breakdown')),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : categoryTotals.isEmpty
          ? const Center(child: Text('No expenses found.'))
          : Column(
        children: [
          const SizedBox(height: 20),
          const Text('This Cycle', style: TextStyle(fontSize: 20)),
          const SizedBox(height: 20),
          SizedBox(
            height: 250,
            child: PieChart(
              PieChartData(
                sections: categoryTotals.entries.map((entry) {
                  final percentage = (entry.value / total * 100).toStringAsFixed(1);
                  return PieChartSectionData(
                    value: entry.value,
                    title: '${entry.key}\n$percentage%',
                    radius: 80,
                    titleStyle: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold),
                  );
                }).toList(),
                sectionsSpace: 2,
                centerSpaceRadius: 40,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
