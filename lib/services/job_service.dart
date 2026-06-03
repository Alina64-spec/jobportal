import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class JobService {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get uid {
    final u = _auth.currentUser;
    if (u == null) throw Exception('Not logged in');
    return u.uid;
  }

  CollectionReference<Map<String, dynamic>> get jobsCol => _db.collection('jobs');

  CollectionReference<Map<String, dynamic>> get savedJobsCol =>
      _db.collection('users').doc(uid).collection('savedJobs');

  CollectionReference<Map<String, dynamic>> get appliedJobsCol =>
      _db.collection('users').doc(uid).collection('appliedJobs');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchJobs() {
    return jobsCol
        .where('isActive', isEqualTo: true)
        .snapshots();
  }


  Stream<DocumentSnapshot<Map<String, dynamic>>> watchSavedDoc(String jobId) {
    return savedJobsCol.doc(jobId).snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchAppliedDoc(String jobId) {
    return appliedJobsCol.doc(jobId).snapshots();
  }

  Future<void> toggleSaveJob(String jobId, bool currentlySaved) async {
    final ref = savedJobsCol.doc(jobId);
    if (currentlySaved) {
      await ref.delete();
    } else {
      await ref.set({
        'jobId': jobId,
        'savedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> applyJob({
    required String jobId,
    required String currentSalary,
    required String expectedSalary,
    required String coverLetter,
    required bool coverLetterGeneratedByAi,
    required Map<String, dynamic> jobSnapshot,
  }) async {
    final ref = appliedJobsCol.doc(jobId);
    final snap = await ref.get();

    if (snap.exists) {
      throw Exception('Already applied');
    }

    await ref.set({
      'jobId': jobId,
      'jobSnapshot': Map<String, dynamic>.from(jobSnapshot),
      'currentSalary': currentSalary.trim(),
      'expectedSalary': expectedSalary.trim(),
      'coverLetter': coverLetter.trim(),
      'coverLetterGeneratedByAi': coverLetterGeneratedByAi,
      'status': 'submitted',
      'appliedAt': FieldValue.serverTimestamp(),
    });
  }


  Stream<QuerySnapshot<Map<String, dynamic>>> watchSavedJobs() {
    return savedJobsCol.orderBy('savedAt', descending: true).snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchJobById(String jobId) {
    return jobsCol.doc(jobId).snapshots();
  }
  Stream<QuerySnapshot<Map<String, dynamic>>> watchAppliedJobs() {
    return appliedJobsCol.orderBy('appliedAt', descending: true).snapshots();
  }

}
