import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DivideExpenseScreen extends StatefulWidget {
  final String groupId;
  final DateTime startDate;
  final DateTime endDate;

  const DivideExpenseScreen({
    super.key,
    required this.groupId,
    required this.startDate,
    required this.endDate,
  });

  @override
  State<DivideExpenseScreen> createState() => _DivideExpenseScreenState();
}

class _DivideExpenseScreenState extends State<DivideExpenseScreen> {
  Map<String, double> memberTotals = {};
  Map<String, String> memberEmails = {};
  bool isLoading = true;
  double equalShare = 0.0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final expensesSnap = await FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.groupId)
          .collection('expenses')
          .where('date', isGreaterThanOrEqualTo: widget.startDate)
          .where('date', isLessThan: widget.endDate)
          .get();

      final Map<String, double> tempTotals = {};
      double totalExpense = 0.0;

      for (var doc in expensesSnap.docs) {
        final uid = doc['addedBy'];
        final amount = (doc['amount'] as num?)?.toDouble() ?? 0.0;
        tempTotals[uid] = (tempTotals[uid] ?? 0.0) + amount;
        totalExpense += amount;
      }

      final membersSnap = await FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.groupId)
          .collection('members')
          .get();

      final Map<String, String> emails = {};
      for (var doc in membersSnap.docs) {
        final uid = doc.id;
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        final name = userDoc['name'] ?? uid;
        emails[uid] = name;
      }

      final memberCount = membersSnap.size;
      final double share = memberCount > 0 ? totalExpense / memberCount : 0.0;

      setState(() {
        memberTotals = tempTotals;
        memberEmails = emails;
        equalShare = share;
        isLoading = false;
      });
    } catch (e) {
      print('Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Divide Expenses')),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ✅ Summary Section
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: ListTile(
              title: const Text(
                'Summary',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Text('Total Group Expense: ₹${(equalShare * memberEmails.length).toStringAsFixed(2)}'),
                  Text('Equal Share per Member: ₹${equalShare.toStringAsFixed(2)}'),
                ],
              ),
            ),
          ),

          // ✅ Per-member breakdown
          ...memberEmails.entries.map((entry) {
            final uid = entry.key;
            final name = entry.value;
            final spent = memberTotals[uid] ?? 0.0;
            final balance = spent - equalShare;

            return Card(
              child: ListTile(
                title: Text(name),
                subtitle: Text('Spent: ₹${spent.toStringAsFixed(2)}'),
                trailing: Text(
                  balance >= 0
                      ? 'Gets ₹${balance.toStringAsFixed(2)}'
                      : 'Owes ₹${(balance * -1).toStringAsFixed(2)}',
                  style: TextStyle(
                    color: balance >= 0 ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

}
