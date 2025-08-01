import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'create_group_screen.dart';
import 'join_group_screen.dart';
import 'invite_screen.dart';
import 'pending_invites_screen.dart';
import 'group_members_screen.dart';

class ManageGroupsScreen extends StatelessWidget {
  final String groupId;

  const ManageGroupsScreen({super.key, required this.groupId});

  Future<String?> _getGroupId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    return userDoc['activeGroupId'];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Groups')),
      body: FutureBuilder<String?>(
        future: _getGroupId(),
        builder: (context, snapshot) {
          final gid = snapshot.data ?? groupId;

          return ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.group_add),
                title: const Text('Join Existing Group'),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const JoinGroupScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.create_new_folder),
                title: const Text('Create New Group'),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateGroupScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.person_add),
                title: const Text('Invite Member'),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => InviteScreen(groupId: gid)));
                },
              ),
              ListTile(
                leading: const Icon(Icons.mail_outline),
                title: const Text('Pending Invitations'),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const PendingInvitesScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.people),
                title: const Text('Group Members'),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => GroupMembersScreen(groupId: gid)));
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
