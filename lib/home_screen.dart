import 'package:flutter/material.dart';
import 'add_expense_screen.dart';
import 'view_expenses_screen.dart';
import 'user_settings_screen.dart';
import 'charts_screen.dart';
import 'compare_expenses_screen.dart';
import 'create_group_screen.dart';
import 'join_group_screen.dart';
import 'invite_screen.dart';
import 'pending_invites_screen.dart';
import 'group_members_screen.dart';
import 'divide_expense_screen.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'manage_groups_screen.dart';



// ... [your imports remain unchanged]

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Stream<DocumentSnapshot> _getUserStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception("User not logged in");
    return FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots();
  }

  List<PieChartSectionData> _buildChartSections(Map<String, double> data) {
    final total = data.values.fold(0.0, (a, b) => a + b);
    return data.entries.map((entry) {
      final percentage = ((entry.value / total) * 100).toStringAsFixed(1);
      return PieChartSectionData(
        value: entry.value,
        title: '${entry.key}\n$percentage%',
        radius: 80,
        titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _getUserStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final userData = snapshot.data!.data() as Map<String, dynamic>;
        final userId = FirebaseAuth.instance.currentUser!.uid;

        String? groupId = userData['activeGroupId'];
        final groupMemberships = Map<String, dynamic>.from(userData['groupMemberships'] ?? {});
        final int cycleStartDay = userData['cycleStartDay'] ?? 1;

        // ✅ Fallback: Fix invalid or missing activeGroupId
        if (groupId == null || !groupMemberships.containsKey(groupId)) {
          if (groupMemberships.isNotEmpty) {
            groupId = groupMemberships.keys.first;
            FirebaseFirestore.instance.collection('users').doc(userId).update({
              'activeGroupId': groupId,
            });
          } else {
            groupId = null;
          }
        }

        if (groupId == null) {
          return Scaffold(
            appBar: AppBar(title: const Text("Family Expense Tracker")),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("You don't belong to any group yet."),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateGroupScreen()));
                    },
                    child: const Text("Create New Group"),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const JoinGroupScreen()));
                    },
                    child: const Text("Join Existing Group"),
                  ),
                  const SizedBox(height: 40),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const PendingInvitesScreen()));
                    },
                    child: const Text("Pending Invitations"),
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('Logout'),
                    onTap: () async {
                      await FirebaseAuth.instance.signOut();
                      if (context.mounted) {
                        Navigator.pushReplacementNamed(context, '/login');
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        }

        final now = DateTime.now();
        final DateTime startDate = now.day >= cycleStartDay
            ? DateTime(now.year, now.month, cycleStartDay)
            : DateTime(now.year, now.month - 1, cycleStartDay);
        final DateTime endDate = DateTime(startDate.year, startDate.month + 1, cycleStartDay);

        return Scaffold(
          appBar: AppBar(title: const Text('Family Expense Tracker')),
          drawer: Drawer(
            child: ListView(
              padding: EdgeInsets.zero, // ✅ removes extra top padding
              children: [
                SizedBox(
                  height: 100,
                  child: Container(
                    color: Colors.grey.shade300, // ✅ light gray background
                    padding: const EdgeInsets.only(top: 40, left: 16, bottom: 12),
                    alignment: Alignment.bottomLeft,
                    child: Image.asset(
                      'assets/images/logo.png',
                      height: 100,
                    ),
                  ),
                ),







                ListTile(
                  leading: const Icon(Icons.list),
                  title: const Text('View Expenses'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ViewExpensesScreen()));
                  },
                ),
                // 🔽 The rest of your ListTiles remain unchanged...

                ListTile(
                  leading: const Icon(Icons.settings),
                  title: const Text('Settings'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const UserSettingsScreen()));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.pie_chart),
                  title: const Text('View Charts'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ChartsScreen()));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.calculate),
                  title: const Text('Divide Expenses'),
                  onTap: () async {
                    Navigator.pop(context);
                    final user = FirebaseAuth.instance.currentUser;
                    if (user == null) return;

                    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
                    final String? userGroupId = userDoc['activeGroupId'];
                    final int cycleStart = userDoc['cycleStartDay'] ?? 1;

                    final now = DateTime.now();
                    final start = now.day >= cycleStart
                        ? DateTime(now.year, now.month, cycleStart)
                        : DateTime(now.year, now.month - 1, cycleStart);
                    final end = DateTime(start.year, start.month + 1, cycleStart);

                    if (context.mounted && userGroupId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DivideExpenseScreen(
                            groupId: userGroupId,
                            startDate: start,
                            endDate: end,
                          ),
                        ),
                      );
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.compare),
                  title: const Text('Compare Expenses'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const CompareExpensesScreen()));
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.sync_alt),
                  title: const Text('Switch Group'),
                  onTap: () async {
                    Navigator.pop(context);
                    final user = FirebaseAuth.instance.currentUser;
                    if (user == null) return;

                    final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
                    final userDoc = await userRef.get();
                    final currentGroupId = userDoc['activeGroupId'];
                    final memberships = Map<String, dynamic>.from(userDoc['groupMemberships'] ?? {});

                    final groupDocs = await Future.wait(memberships.keys.map((gid) async {
                      final doc = await FirebaseFirestore.instance.collection('groups').doc(gid).get();
                      final name = doc.data()?['name'] ?? gid;
                      return {'id': gid, 'name': name};
                    }));

                    final selectedGroupId = await showDialog<String>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Switch Group'),
                        content: SizedBox(
                          width: double.maxFinite,
                          child: ListView(
                            shrinkWrap: true,
                            children: groupDocs.map((group) {
                              return RadioListTile<String>(
                                title: Text(group['name']),
                                value: group['id'],
                                groupValue: currentGroupId,
                                onChanged: (value) => Navigator.pop(context, value),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    );

                    if (selectedGroupId != null && selectedGroupId != currentGroupId) {
                      await userRef.update({'activeGroupId': selectedGroupId});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Switched to group: $selectedGroupId')),
                      );
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.groups),
                  title: const Text('Manage Groups'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ManageGroupsScreen(groupId: groupId!)),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Logout'),
                  onTap: () async {
                    await FirebaseAuth.instance.signOut();
                    if (context.mounted) {
                      Navigator.pushReplacementNamed(context, '/login');
                    }
                  },
                ),
              ],
            ),
          ),
          body: FutureBuilder<DocumentSnapshot>(
            future: FirebaseFirestore.instance.collection('groups').doc(groupId).get(),
            builder: (context, groupSnapshot) {
              if (!groupSnapshot.hasData) return const Center(child: CircularProgressIndicator());
              final groupData = groupSnapshot.data!.data() as Map<String, dynamic>;
              final groupName = groupData['name'] ?? 'Unnamed Group';

              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('groups')
                    .doc(groupId)
                    .collection('expenses')
                    .where('date', isGreaterThanOrEqualTo: startDate)
                    .where('date', isLessThan: endDate)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  final docs = snapshot.data!.docs;

                  final Map<String, double> categoryTotals = {};
                  for (var doc in docs) {
                    final category = doc['category'] ?? 'Other';
                    final amount = (doc['amount'] as num?)?.toDouble() ?? 0.0;
                    categoryTotals[category] = (categoryTotals[category] ?? 0.0) + amount;
                  }

                  return Column(
                    children: [
                      const SizedBox(height: 16),
                      Text('Group: $groupName', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Group ID: $groupId', style: const TextStyle(fontSize: 14, color: Colors.grey)),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 18),
                            tooltip: 'Copy Group ID',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: groupId!));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Group ID copied to clipboard')),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text('Current Cycle Summary', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 20),
                      if (docs.isEmpty)
                        const Text('No expenses for this cycle yet.')
                      else
                        SizedBox(
                          height: 250,
                          child: PieChart(
                            PieChartData(
                              sections: _buildChartSections(categoryTotals),
                              centerSpaceRadius: 40,
                              sectionsSpace: 2,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
              );
            },
            child: const Icon(Icons.add),
            tooltip: 'Add Expense',
          ),
        );
      },
    );
  }
}
