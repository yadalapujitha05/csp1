import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firestore_service.dart';

class OfficerPage extends StatefulWidget {
  const OfficerPage({super.key});

  @override
  State<OfficerPage> createState() => _OfficerPageState();
}

class _OfficerPageState extends State<OfficerPage> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _solutionController = TextEditingController();

  void _showSolutionDialog(String problemId, String problem) {
    _solutionController.clear();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Provide Solution'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(problem, style: const TextStyle(fontStyle: FontStyle.italic)),
              const SizedBox(height: 16),
              TextField(
                controller: _solutionController,
                decoration: const InputDecoration(
                  labelText: 'Your Solution',
                  border: OutlineInputBorder(),
                ),
                maxLines: 4,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (_solutionController.text.isNotEmpty) {
                  // Store the text and then await.
                  final solutionText = _solutionController.text;
                  await _firestoreService.addSolution(problemId, solutionText);

                  // Check if the widget is still mounted before using its context.
                  if (!mounted) return;
                  // ignore: use_build_context_synchronously
                  Navigator.of(context).pop();
                  await _firestoreService.addSolution(problemId, _solutionController.text);
                  // ignore: use_build_context_synchronously
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Solution submitted successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Officer Dashboard'),
        backgroundColor: const Color(0xFF0288D1),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestoreService.getProblems(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No problems submitted yet.'));
          }

          final problems = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: problems.length,
            itemBuilder: (context, index) {
              final problemDoc = problems[index];
              final data = problemDoc.data() as Map<String, dynamic>;
              final bool isSolved = data['status'] == 'solved';

              return Card(
                elevation: 3,
                margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isSolved ? Colors.green.shade200 : Colors.orange.shade200,
                    width: 1,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  title: Text(
                    data['problem'],
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('From: ${data['username']}'),
                        const SizedBox(height: 8),
                        if (isSolved)
                          Text(
                            'Solution: ${data['solution']}',
                            style: TextStyle(color: Colors.green.shade800),
                          )
                        else
                          const Text(
                            'Status: Pending Solution',
                            style: TextStyle(color: Colors.orange),
                          ),
                      ],
                    ),
                  ),
                  trailing: isSolved
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : ElevatedButton(
                          onPressed: () => _showSolutionDialog(problemDoc.id, data['problem']),
                          child: const Text('Solve'),
                        ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}