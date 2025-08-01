import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class InviteScreen extends StatefulWidget {
  final String groupId;
  const InviteScreen({super.key, required this.groupId});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final _emailController = TextEditingController();
  String? _message;

  Future<void> _sendInvite() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final emailToInvite = _emailController.text.trim();
    if (emailToInvite.isEmpty) {
      setState(() => _message = "Please enter an email address.");
      return;
    }

    // Check if user exists
    final userQuery = await FirebaseFirestore.instance
        .collection('users')
        .where('email', isEqualTo: emailToInvite)
        .get();

    if (userQuery.docs.isEmpty) {
      setState(() => _message = "No user found with this email.");
      return;
    }

    final invitedUserDoc = userQuery.docs.first;
    final groupMemberships = Map<String, dynamic>.from(invitedUserDoc['groupMemberships'] ?? {});
    if (groupMemberships.containsKey(widget.groupId)) {
      setState(() => _message = "User is already a member of this group.");
      return;
    }

    // Check if invite already pending
    final existingInvite = await FirebaseFirestore.instance
        .collection('groupInvites')
        .where('invitedEmail', isEqualTo: emailToInvite)
        .where('groupId', isEqualTo: widget.groupId)
        .where('status', isEqualTo: 'pending')
        .get();

    if (existingInvite.docs.isNotEmpty) {
      setState(() => _message = "An invitation is already pending for this user.");
      return;
    }

    // Send invitation
    await FirebaseFirestore.instance.collection('groupInvites').add({
      'invitedEmail': emailToInvite,
      'groupId': widget.groupId,
      'invitedBy': user.uid,
      'status': 'pending',
      'sentAt': DateTime.now(),
    });

    setState(() {
      _message = "Invitation sent!";
      _emailController.clear();
    });
  }

  Future<bool> _isCurrentUserAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final doc = await FirebaseFirestore.instance
        .collection('groups')
        .doc(widget.groupId)
        .collection('members')
        .doc(user.uid)
        .get();

    return doc.exists && doc['role'] == 'admin';
  }

  Future<Map<String, String>> _fetchUserNames(List<String> userIds) async {
    if (userIds.isEmpty) return {};

    final Map<String, String> result = {};
    for (var i = 0; i < userIds.length; i += 10) {
      final chunk = userIds.sublist(i, i + 10 > userIds.length ? userIds.length : i + 10);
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
    final invitesQuery = FirebaseFirestore.instance
        .collection('groupInvites')
        .where('groupId', isEqualTo: widget.groupId)
        .where('status', isEqualTo: 'pending');

    return Scaffold(
      appBar: AppBar(title: const Text('Invite Member')),
      body: FutureBuilder<bool>(
        future: _isCurrentUserAdmin(),
        builder: (context, adminSnapshot) {
          final isAdmin = adminSnapshot.data ?? false;

          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('Enter email address to invite:'),
                TextField(
                  controller: _emailController,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: _sendInvite,
                  child: const Text('Send Invite'),
                ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(_message!, style: const TextStyle(color: Colors.green)),
                  ),
                const SizedBox(height: 24),
                if (isAdmin)
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: invitesQuery.snapshots(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                        final invites = snapshot.data!.docs;
                        if (invites.isEmpty) return const Text("No pending invites.");

                        final inviterIds = invites.map((doc) => doc['invitedBy'] as String).toSet().toList();

                        return FutureBuilder<Map<String, String>>(
                          future: _fetchUserNames(inviterIds),
                          builder: (context, userSnapshot) {
                            final userMap = userSnapshot.data ?? {};

                            return ListView.builder(
                              itemCount: invites.length,
                              itemBuilder: (context, index) {
                                final invite = invites[index];
                                final email = invite['invitedEmail'];
                                final invitedByUid = invite['invitedBy'];
                                final invitedByName = userMap[invitedByUid] ?? invitedByUid;

                                return ListTile(
                                  title: Text("Invited: $email"),
                                  subtitle: Text("By: $invitedByName"),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.cancel, color: Colors.red),
                                    tooltip: 'Cancel Invitation',
                                    onPressed: () async {
                                      await invite.reference.update({'status': 'cancelled'});
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Cancelled invite to $email')),
                                      );
                                    },
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
