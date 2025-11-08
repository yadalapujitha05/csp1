import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> addPondData({
    required String userId,
    required String? waterType,
    required String species,
    required String pondSize,
    required String feed,
    required String feedQuantity,
    String? fishCount, // New field
    String? avgFishWeight, // New field
    required String time,
  }) {
    return _db.collection('pond_data').add({
      'userId': userId,
      'water_type': waterType,
      'species': species,
      'pond_size': pondSize,
      'feed': feed,
      'feed_quantity': feedQuantity,
      'fish_count': fishCount,
      'avg_fish_weight': avgFishWeight,
      'time': time,
      'created_at': FieldValue.serverTimestamp()
    });
  }

  // Method to get all pond data for a specific user
  Stream<QuerySnapshot> getPondDataForUser(String userId) {
    return _db
        .collection('pond_data')
        .where('userId', isEqualTo: userId)
        .snapshots();
  }

  // Method to create a user document in the 'users' collection
  Future<void> addUser({
    required String uid,
    required String username,
    required String email,
    required String role,
  }) {
    return _db.collection('users').doc(uid).set({
      'username': username,
      'email': email,
      'role': role,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  // Method to get user data (including role)
  Future<DocumentSnapshot> getUser(String uid) {
    return _db.collection('users').doc(uid).get();
  }

  // Method for farmer to submit a problem
  Future<void> addProblem({
    required String userId,
    required String username,
    required String problem,
  }) {
    return _db.collection('problems').add({
      'userId': userId,
      'username': username,
      'problem': problem,
      'solution': null, // Initially no solution
      'status': 'pending', // e.g., pending, solved
      'submitted_at': FieldValue.serverTimestamp(),
    });
  }

  // Method for officer to get all problems
  Stream<QuerySnapshot> getProblems() {
    return _db.collection('problems').orderBy('submitted_at', descending: true).snapshots();
  }

  // Method for officer to add a solution
  Future<void> addSolution(String problemId, String solution) {
    return _db.collection('problems').doc(problemId).update({
      'solution': solution,
      'status': 'solved',
    });
  }
}