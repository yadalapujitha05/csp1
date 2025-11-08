import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';

class ProblemsPage extends StatefulWidget {
  const ProblemsPage({super.key});

  @override
  State<ProblemsPage> createState() => _ProblemsPageState();
}

class _ProblemsPageState extends State<ProblemsPage> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _problemController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  Future<void> _submitProblem() async {
    if (_formKey.currentState!.validate()) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await _firestoreService.addProblem(
          userId: user.uid,
          username: user.displayName ?? 'Anonymous Farmer',
          problem: _problemController.text,
        );
        _problemController.clear();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Your problem has been submitted!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Problems'),
        backgroundColor: const Color(0xFF0288D1),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Form to submit a new problem
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Report a Problem', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _problemController,
                        decoration: const InputDecoration(
                          labelText: 'Describe your problem here...',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                        validator: (value) => value!.isEmpty ? 'Please describe the problem.' : null,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _submitProblem,
                        child: const Text('Submit Problem'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text('Submitted Problems', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(),
            // List of submitted problems
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestoreService.getProblems(), // Reusing getProblems and filtering locally
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  
                  final userProblems = snapshot.data!.docs.where((doc) => doc['userId'] == userId).toList();

                  if (userProblems.isEmpty) {
                    return const Center(child: Text('You have not submitted any problems.'));
                  }

                  return ListView.builder(
                    itemCount: userProblems.length,
                    itemBuilder: (context, index) {
                      final doc = userProblems[index];
                      final data = doc.data() as Map<String, dynamic>;
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        child: ListTile(
                          title: Text(data['problem']),
                          subtitle: data['solution'] != null
                              ? Text('Solution: ${data['solution']}', style: const TextStyle(color: Colors.green))
                              : const Text('Status: Pending', style: TextStyle(color: Colors.orange)),
                          trailing: data['status'] == 'solved'
                              ? const Icon(Icons.check_circle, color: Colors.green)
                              : const Icon(Icons.hourglass_top, color: Colors.orange),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}