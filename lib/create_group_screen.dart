import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final TextEditingController _nameController = TextEditingController();
  bool _creating = false;

  Future<void> _createGroup() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final groupName = _nameController.text.trim();
    if (groupName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Group name cannot be empty')),
      );
      return;
    }

    setState(() => _creating = true);

    try {
      // 1. Create group
      final groupRef = await FirebaseFirestore.instance.collection('groups').add({
        'name': groupName,
        'createdBy': user.uid,
        'createdAt': DateTime.now(),
      });

      final groupId = groupRef.id;

      // 2. Add user to group as admin
      await groupRef.collection('members').doc(user.uid).set({
        'role': 'admin',
        'joinedAt': DateTime.now(),
      });

      // 3. Update user document with activeGroupId and groupMemberships
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'activeGroupId': groupId,
        'groupMemberships.$groupId': true,
      }, SetOptions(merge: true));

      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error creating group: $e')),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Group')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Group Name'),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _creating ? null : _createGroup,
              child: _creating
                  ? const CircularProgressIndicator()
                  : const Text('Create Group'),
            ),
          ],
        ),
      ),
    );
  }
}
