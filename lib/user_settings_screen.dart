import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserSettingsScreen extends StatefulWidget {
  const UserSettingsScreen({super.key});

  @override
  State<UserSettingsScreen> createState() => _UserSettingsScreenState();
}

class _UserSettingsScreenState extends State<UserSettingsScreen> {
  final TextEditingController _nameController = TextEditingController();
  int _selectedDay = 1;
  bool _isAdmin = false;
  bool _loading = true;
  String? _groupId;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc =
    await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final userData = userDoc.data();
    _groupId = userData?['activeGroupId'];

    _nameController.text = userData?['name'] ?? '';

    if (_groupId != null) {
      final memberDoc = await FirebaseFirestore.instance
          .collection('groups')
          .doc(_groupId)
          .collection('members')
          .doc(user.uid)
          .get();
      final memberData = memberDoc.data();
      if (memberData != null && memberData['role'] == 'admin') {
        _isAdmin = true;
      }


      final groupSettings = await FirebaseFirestore.instance
          .collection('groups')
          .doc(_groupId)
          .collection('settings')
          .doc('config')
          .get();
      _selectedDay = groupSettings.data()?['cycleStartDay'] ?? 1;
    }

    setState(() => _loading = false);
  }

  Future<void> _saveSettings() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _groupId == null) return;

    // Save name to user doc
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'name': _nameController.text.trim(),
    });

    // Save cycleStartDay only if admin
    if (_isAdmin) {
      await FirebaseFirestore.instance
          .collection('groups')
          .doc(_groupId)
          .collection('settings')
          .doc('config')
          .set({'cycleStartDay': _selectedDay});
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Settings saved')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('User Settings')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Your Name'),
            ),
            const SizedBox(height: 16),
            _isAdmin
                ? DropdownButtonFormField<int>(
              value: _selectedDay,
              decoration: const InputDecoration(labelText: 'Cycle Start Day'),
              items: List.generate(28, (i) => i + 1)
                  .map((day) => DropdownMenuItem(
                value: day,
                child: Text('Day $day'),
              ))
                  .toList(),
              onChanged: (val) => setState(() => _selectedDay = val!),
            )
                : Text(
              'Cycle Start Day: Day $_selectedDay',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saveSettings,
              child: const Text('Save Settings'),
            ),
          ],
        ),
      ),
    );
  }
}
