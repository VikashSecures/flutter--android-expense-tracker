import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GroupMembersScreen extends StatelessWidget {
  final String groupId;
  const GroupMembersScreen({super.key, required this.groupId});

  Future<bool> _isCurrentUserAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final memberDoc = await FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(user.uid)
        .get();

    return memberDoc.exists && memberDoc['role'] == 'admin';
  }

  Future<void> _promoteToAdmin(String userId) async {
    await FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(userId)
        .update({'role': 'admin'});
  }

  Future<void> _removeMember(String userId) async {
    final memberRef = FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(userId);

    final memberSnapshot = await memberRef.get();
    final wasAdmin = memberSnapshot.exists && memberSnapshot['role'] == 'admin';

    await memberRef.delete();

    final userRef = FirebaseFirestore.instance.collection('users').doc(userId);
    final userDoc = await userRef.get();
    final memberships = Map<String, dynamic>.from(userDoc['groupMemberships'] ?? {});
    memberships.remove(groupId);
    final newActiveGroup = memberships.keys.isNotEmpty ? memberships.keys.first : null;

    await userRef.update({
      'groupMemberships.$groupId': FieldValue.delete(),
      'activeGroupId': newActiveGroup,
    });

    if (wasAdmin) {
      final admins = await FirebaseFirestore.instance
          .collection('groups')
          .doc(groupId)
          .collection('members')
          .where('role', isEqualTo: 'admin')
          .get();

      if (admins.docs.isEmpty) {
        final members = await FirebaseFirestore.instance
            .collection('groups')
            .doc(groupId)
            .collection('members')
            .orderBy('joinedAt')
            .limit(1)
            .get();

        if (members.docs.isNotEmpty) {
          final newAdminId = members.docs.first.id;
          await FirebaseFirestore.instance
              .collection('groups')
              .doc(groupId)
              .collection('members')
              .doc(newAdminId)
              .update({'role': 'admin'});
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;
    final membersRef = FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('members');

    return FutureBuilder<bool>(
      future: _isCurrentUserAdmin(),
      builder: (context, adminSnapshot) {
        if (!adminSnapshot.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final isAdmin = adminSnapshot.data!;

        return Scaffold(
          appBar: AppBar(title: const Text('Group Members')),
          body: Column(
            children: [
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: membersRef.snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final members = snapshot.data!.docs;
                    if (members.isEmpty) {
                      return const Center(child: Text('No members found.'));
                    }

                    return ListView.builder(
                      itemCount: members.length,
                      itemBuilder: (context, index) {
                        final member = members[index];
                        final memberId = member.id;
                        final role = member['role'];

                        return FutureBuilder<DocumentSnapshot>(
                          future: FirebaseFirestore.instance.collection('users').doc(memberId).get(),
                          builder: (context, userSnapshot) {
                            if (!userSnapshot.hasData) {
                              return const ListTile(title: Text("Loading..."));
                            }

                            final userData = userSnapshot.data!.data() as Map<String, dynamic>;
                            final name = userData['name'] ?? userData['email'] ?? memberId;

                            return ListTile(
                              title: Text(
                                role == 'admin' ? '$name (Admin)' : name,
                                style: TextStyle(
                                  fontWeight: role == 'admin' ? FontWeight.bold : FontWeight.normal,
                                  color: role == 'admin' ? Colors.deepPurple : null,
                                ),
                              ),
                              trailing: isAdmin && memberId != currentUserId
                                  ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (role != 'admin')
                                    IconButton(
                                      icon: const Icon(Icons.arrow_upward, color: Colors.blue),
                                      tooltip: 'Promote to Admin',
                                      onPressed: () async {
                                        final confirmed = await showDialog<bool>(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: const Text('Promote to Admin'),
                                            content: Text('Make $name an admin?'),
                                            actions: [
                                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Promote')),
                                            ],
                                          ),
                                        );
                                        if (confirmed == true) {
                                          await _promoteToAdmin(memberId);
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$name is now an admin')));
                                        }
                                      },
                                    ),
                                  if (role != 'admin')
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle, color: Colors.red),
                                      tooltip: 'Remove Member',
                                      onPressed: () async {
                                        final confirmed = await showDialog<bool>(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: const Text('Remove Member'),
                                            content: Text('Remove $name from the group?'),
                                            actions: [
                                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
                                            ],
                                          ),
                                        );
                                        if (confirmed == true) {
                                          await _removeMember(memberId);
                                        }
                                      },
                                    ),
                                ],
                              )
                                  : null,
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
              FutureBuilder<DocumentSnapshot>(
                future: membersRef.doc(currentUserId).get(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox();
                  final role = snapshot.data?.data() != null ? snapshot.data!['role'] : null;

                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.exit_to_app),
                      label: const Text('Leave Group'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Leave Group'),
                            content: const Text('Are you sure you want to leave this group?'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Leave')),
                            ],
                          ),
                        );

                        if (confirmed != true) return;

                        final membersSnapshot = await membersRef.get();
                        final others = membersSnapshot.docs.where((doc) => doc.id != currentUserId).toList();

                        if (role == 'admin' && others.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("You cannot leave as the only admin/member.")),
                          );
                          return;
                        }

                        if (role == 'admin') {
                          final newAdminId = await showDialog<String>(
                            context: context,
                            builder: (context) => SimpleDialog(
                              title: const Text('Select new admin before leaving'),
                              children: others.map((doc) {
                                return SimpleDialogOption(
                                  child: Text(doc.id),
                                  onPressed: () => Navigator.pop(context, doc.id),
                                );
                              }).toList(),
                            ),
                          );

                          if (newAdminId == null) return;

                          await _promoteToAdmin(newAdminId);
                        }

                        await _removeMember(currentUserId);
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
