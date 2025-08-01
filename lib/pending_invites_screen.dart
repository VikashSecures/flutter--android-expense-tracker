import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PendingInvitesScreen extends StatefulWidget {
  const PendingInvitesScreen({super.key});

  @override
  State<PendingInvitesScreen> createState() => _PendingInvitesScreenState();
}

class _PendingInvitesScreenState extends State<PendingInvitesScreen> {
  late String currentUserEmail;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEmail();
  }

  void _loadEmail() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        currentUserEmail = user.email!;
        isLoading = false;
      });
    }
  }

  Future<void> _acceptInvite(DocumentSnapshot inviteDoc) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final groupId = inviteDoc['groupId'];

    await FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(user.uid)
        .set({
      'role': 'member',
      'joinedAt': DateTime.now(),
    });

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'groupMemberships.$groupId': true,
      'activeGroupId': groupId,
    }, SetOptions(merge: true));

    await inviteDoc.reference.update({'status': 'accepted'});

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("You joined the group!")),
    );
  }

  Future<void> _rejectInvite(DocumentSnapshot inviteDoc) async {
    await inviteDoc.reference.update({'status': 'rejected'});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Invite declined.")));
  }

  Future<Map<String, String>> _fetchInviterNames(List<String> inviterUids) async {
    if (inviterUids.isEmpty) return {};

    final Map<String, String> result = {};

    for (var i = 0; i < inviterUids.length; i += 10) {
      final chunk = inviterUids.sublist(i, i + 10 > inviterUids.length ? inviterUids.length : i + 10);
      final query = await FirebaseFirestore.instance
          .collection('users')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();

      for (var doc in query.docs) {
        result[doc.id] = doc['name'] ?? doc.id;
      }
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final invitesQuery = FirebaseFirestore.instance
        .collection('groupInvites')
        .where('invitedEmail', isEqualTo: currentUserEmail)
        .where('status', isEqualTo: 'pending');

    return Scaffold(
      appBar: AppBar(title: const Text('Pending Invitations')),
      body: StreamBuilder<QuerySnapshot>(
        stream: invitesQuery.snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final invites = snapshot.data!.docs;
          if (invites.isEmpty) return const Center(child: Text("No pending invites."));

          final inviterUids = invites.map((doc) => doc['invitedBy'] as String).toSet().toList();

          return FutureBuilder<Map<String, String>>(
            future: _fetchInviterNames(inviterUids),
            builder: (context, userSnapshot) {
              final nameMap = userSnapshot.data ?? {};

              return ListView.builder(
                itemCount: invites.length,
                itemBuilder: (context, index) {
                  final invite = invites[index];
                  final groupId = invite['groupId'];
                  final invitedByUid = invite['invitedBy'];
                  final inviterName = nameMap[invitedByUid] ?? invitedByUid;

                  return Card(
                    child: ListTile(
                      title: Text("Group ID: $groupId"),
                      subtitle: Text("Invited by: $inviterName"),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.check, color: Colors.green),
                            onPressed: () => _acceptInvite(invite),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: () => _rejectInvite(invite),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
