import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class JoinGroupScreen extends StatefulWidget {
  const JoinGroupScreen({super.key});

  @override
  State<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends State<JoinGroupScreen> {
  final TextEditingController _groupIdController = TextEditingController();
  String? _error;

  Future<void> _joinGroup() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final groupId = _groupIdController.text.trim();

    // Verify if group exists
    final groupDoc = await FirebaseFirestore.instance.collection('groups').doc(groupId).get();
    if (!groupDoc.exists) {
      setState(() {
        _error = 'Group not found';
      });
      return;
    }

    // Add user as member
    await FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(user.uid)
        .set({
      'role': 'member',
      'joinedAt': DateTime.now(),
    });

    // Update user's groupId
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'groupId': groupId,
    }, SetOptions(merge: true));

    // Success: navigate back
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Join Group')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text('Enter Group ID to join:', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 20),
            TextField(
              controller: _groupIdController,
              decoration: const InputDecoration(labelText: 'Group ID'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _joinGroup,
              child: const Text('Join'),
            ),
          ],
        ),
      ),
    );
  }
}
