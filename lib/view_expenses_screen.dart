import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'edit_expense_screen.dart';

class ViewExpensesScreen extends StatefulWidget {
  const ViewExpensesScreen({super.key});

  @override
  State<ViewExpensesScreen> createState() => _ViewExpensesScreenState();
}

class _ViewExpensesScreenState extends State<ViewExpensesScreen> {
  Map<String, String> _memberNames = {};
  List<Map<String, dynamic>> _cycleOptions = [];
  int _selectedIndex = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final groupId = userDoc['activeGroupId'];

    final groupSettingsDoc = await FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('settings')
        .doc('config')
        .get();

    final cycleStartDay = groupSettingsDoc.data()?['cycleStartDay'] ?? 1;
    _cycleOptions = _generateCycleOptions(6, cycleStartDay);
    _selectedIndex = _cycleOptions.length - 1;

    await _fetchMemberNames(groupId);

    setState(() {
      _loading = false;
    });
  }

  List<Map<String, dynamic>> _generateCycleOptions(int count, int cycleStartDay) {
    final now = DateTime.now();
    final base = now.day >= cycleStartDay
        ? DateTime(now.year, now.month, cycleStartDay)
        : DateTime(now.year, now.month - 1, cycleStartDay);

    List<Map<String, dynamic>> cycles = [];
    for (int i = count - 1; i >= 0; i--) {
      final start = DateTime(base.year, base.month - i, cycleStartDay);
      final end = DateTime(start.year, start.month + 1, cycleStartDay);
      final label = '${_formatDate(start)} → ${_formatDate(end)}';
      cycles.add({'label': label, 'start': start, 'end': end});
    }
    return cycles;
  }

  String _formatDate(DateTime date) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${date.day} ${months[date.month]} ${date.year}';
  }

  Future<void> _fetchMemberNames(String groupId) async {
    final members = await FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .get();

    Map<String, String> names = {};
    for (var member in members.docs) {
      final uid = member.id;
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final name = userDoc['name'] ?? uid;
      names[uid] = name;
    }

    setState(() {
      _memberNames = names;
    });
  }

  Future<void> _generatePdf() async {
    final pdf = pw.Document();
    final cycle = _cycleOptions[_selectedIndex];
    final startDate = cycle['start'] as DateTime;
    final endDate = cycle['end'] as DateTime;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final groupId = userDoc['activeGroupId'];

    final groupDoc = await FirebaseFirestore.instance.collection('groups').doc(groupId).get();
    final groupName = groupDoc['name'] ?? 'Group';

    final logoBytes = await rootBundle.load('assets/images/logo.png');
    final logoImage = pw.MemoryImage(logoBytes.buffer.asUint8List());

    final expensesRef = FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('expenses');

    final snapshot = await expensesRef
        .where('date', isGreaterThanOrEqualTo: startDate)
        .where('date', isLessThan: endDate)
        .orderBy('date')
        .get();

    double total = 0;
    final rows = <pw.Widget>[];

    for (var doc in snapshot.docs) {
      final data = doc.data();
      final amount = (data['amount'] ?? 0).toDouble();
      total += amount;

      final date = (data['date'] as Timestamp).toDate();
      final formattedDate = '${date.year}-${date.month}-${date.day}';
      final addedBy = _memberNames[data['addedBy']] ?? 'Unknown';
      final category = data['category'] ?? 'Other';
      final note = data['note'] ?? '';

      rows.add(pw.Text(
        '₹${amount.toStringAsFixed(2)} • $formattedDate • $category • $addedBy • Note: $note',
        style: const pw.TextStyle(fontSize: 12),
      ));
    }

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Image(logoImage, width: 60),
              pw.Text(groupName, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Text('Cycle: ${_formatDate(startDate)} → ${_formatDate(endDate)}'),
          pw.Text('Total: ₹${total.toStringAsFixed(2)}'),
          pw.SizedBox(height: 10),
          ...rows,
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/group_expenses_report.pdf');
    await file.writeAsBytes(await pdf.save());

    await Share.shareXFiles([XFile(file.path)], text: 'Group Expenses Report');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _cycleOptions.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final startDate = _cycleOptions[_selectedIndex]['start'];
    final endDate = _cycleOptions[_selectedIndex]['end'];

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser!.uid)
          .get(),
      builder: (context, userSnap) {
        if (!userSnap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final groupId = userSnap.data!['activeGroupId'];
        final expensesRef = FirebaseFirestore.instance
            .collection('groups')
            .doc(groupId)
            .collection('expenses');

        return Scaffold(
          appBar: AppBar(
            title: const Text('Group Expenses'),
            actions: [
              IconButton(
                icon: const Icon(Icons.picture_as_pdf),
                tooltip: 'Export as PDF',
                onPressed: _generatePdf,
              ),
            ],
          ),
          body: Column(
            children: [
              Container(
                width: double.infinity,
                color: Colors.deepPurple.shade50,
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Cycle: ${_formatDate(startDate)} → ${_formatDate(endDate)}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          builder: (_) => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(_cycleOptions.length, (i) {
                              return ListTile(
                                title: Text(_cycleOptions[i]['label']),
                                selected: i == _selectedIndex,
                                onTap: () {
                                  setState(() => _selectedIndex = i);
                                  Navigator.pop(context);
                                },
                              );
                            }),
                          ),
                        );
                      },
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: const Text('Change'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: expensesRef
                      .where('date', isGreaterThanOrEqualTo: startDate)
                      .where('date', isLessThan: endDate)
                      .orderBy('date', descending: true)
                      .snapshots(),
                  builder: (context, expenseSnap) {
                    if (!expenseSnap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final docs = expenseSnap.data!.docs;
                    if (docs.isEmpty) {
                      return const Center(child: Text('No expenses found for this cycle.'));
                    }

                    double total = 0;
                    final Map<String, List<QueryDocumentSnapshot>> grouped = {};

                    for (var doc in docs) {
                      final data = doc.data() as Map<String, dynamic>;
                      final category = data['category'] ?? 'Other';
                      final amount = (data['amount'] ?? 0).toDouble();
                      total += amount;
                      grouped.putIfAbsent(category, () => []).add(doc);
                    }

                    return Column(
                      children: [
                        Container(
                          width: double.infinity,
                          color: Colors.deepPurple.shade100,
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'Total: ₹${total.toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            children: grouped.entries.expand((entry) {
                              return entry.value.map((doc) {
                                final data = doc.data() as Map<String, dynamic>;
                                final amount = data['amount'];
                                final note = data['note'] ?? '';
                                final date = (data['date'] as Timestamp).toDate();
                                final formattedDate = '${date.year}-${date.month}-${date.day}';
                                final addedBy = data['addedBy'];
                                final addedByName = _memberNames[addedBy] ?? 'Unknown';

                                return ListTile(
                                  title: Text('₹${amount.toStringAsFixed(2)} on $formattedDate'),
                                  subtitle: Text('By: $addedByName\nCategory: ${data['category']}\nNote: $note'),
                                  isThreeLine: true,
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (value) async {
                                      if (value == 'edit') {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => EditExpenseScreen(
                                              expenseId: doc.id,
                                              expense: data,
                                            ),
                                          ),
                                        );
                                      } else if (value == 'delete') {
                                        await expensesRef.doc(doc.id).delete();
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Expense deleted')),
                                        );
                                      }
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                                    ],
                                  ),
                                );
                              }).toList();
                            }).toList(),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
