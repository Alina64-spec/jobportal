import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PortfolioService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get uid {
    final u = _auth.currentUser;
    if (u == null) throw Exception("Not logged in");
    return u.uid;
  }
  DocumentReference<Map<String, dynamic>> get userDoc =>
      _db.collection('users').doc(uid);

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchUser() {
    return userDoc.snapshots();
  }

  Future<int> getPortfolioStep() async {
    final snap = await userDoc.get();
    final data = snap.data() ?? {};
    return (data['portfolioStep'] ?? 0) as int;
  }

  Future<void> setPortfolioStep(int step) async {
    await userDoc.set({
      'portfolioStep': step,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> completePortfolio() async {
    await userDoc.set({
      'portfolioStep': 6,
      'portfolioComplete': 1.0,
      'portfolioCompletedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------- MAIN PORTFOLIO DOC ----------
  DocumentReference<Map<String, dynamic>> get mainDoc =>
      _db.collection('users').doc(uid).collection('portfolio').doc('main');



  // ---------- MAIN PROFILE ----------
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMain() {
    return mainDoc.snapshots();
  }

  Future<void> saveMain(Map<String, dynamic> data) async {
    await mainDoc.set(
      {
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<bool> hasPortfolioContent() async {
    final mainSnap = await mainDoc.get();
    final mainData = mainSnap.data() ?? {};
    final hasMainData = [
      'name',
      'email',
      'phone',
      'whatsapp',
      'linkedin',
      'dob',
      'gender',
      'address',
      'aboutMe',
    ].any((key) => (mainData[key] ?? '').toString().trim().isNotEmpty);

    if (hasMainData) return true;

    final languagesSnap = await languagesMainDoc.get();
    final motherTongue =
        (languagesSnap.data()?['motherTongue'] ?? '').toString().trim();
    if (motherTongue.isNotEmpty) return true;

    final educationSnap = await educationCol.limit(1).get();
    if (educationSnap.docs.isNotEmpty) return true;

    final experienceSnap = await experienceCol.limit(1).get();
    if (experienceSnap.docs.isNotEmpty) return true;

    final projectSnap = await projectsCol.limit(1).get();
    if (projectSnap.docs.isNotEmpty) return true;

    final skillSnap = await skillsCol.limit(1).get();
    if (skillSnap.docs.isNotEmpty) return true;

    final languageItemsSnap = await otherLanguagesCol.limit(1).get();
    return languageItemsSnap.docs.isNotEmpty;
  }

  Future<void> clearPortfolioContent() async {
    await Future.wait([
      _deleteCollectionDocs(educationCol),
      _deleteCollectionDocs(experienceCol),
      _deleteCollectionDocs(projectsCol),
      _deleteCollectionDocs(skillsCol),
      _deleteCollectionDocs(otherLanguagesCol),
    ]);

    await mainDoc.set({
      'name': '',
      'email': '',
      'phone': '',
      'whatsapp': '',
      'linkedin': '',
      'dob': '',
      'gender': '',
      'address': '',
      'aboutMe': '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await languagesMainDoc.set({
      'motherTongue': '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------- EDUCATION ----------
  CollectionReference<Map<String, dynamic>> get educationCol =>
      _db.collection('users').doc(uid).collection('portfolio').doc('education').collection('items');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchEducation() {
    return educationCol.orderBy('from', descending: true).snapshots();
  }

  Future<void> addEducation(Map<String, dynamic> data) async {
    await educationCol.add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteEducation(String id) async {
    await educationCol.doc(id).delete();
  }


  //=========Experience=======
  CollectionReference<Map<String, dynamic>> get experienceCol =>
      _db.collection('users').doc(uid).collection('portfolio').doc('experience').collection('items');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchExperience() {
    return experienceCol.orderBy('from', descending: true).snapshots();
  }

  Future<void> addExperience(Map<String, dynamic> data) async {
    await experienceCol.add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteExperience(String id) async {
    await experienceCol.doc(id).delete();
  }

  // ---------- PROJECTS COLLECTION ----------
  CollectionReference<Map<String, dynamic>> get projectsCol =>
      _db.collection('users').doc(uid).collection('portfolio').doc('projects').collection('items');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchProjects() {
    return projectsCol.orderBy('from', descending: true).snapshots();
  }

  Future<void> addProject(Map<String, dynamic> data) async {
    await projectsCol.add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteProject(String id) async {
    await projectsCol.doc(id).delete();
  }
// ---------- SKILLS COLLECTION ----------
  CollectionReference<Map<String, dynamic>> get skillsCol =>
      _db.collection('users').doc(uid).collection('portfolio').doc('skills').collection('items');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchSkills() {
    // order by createdAt so latest shows first (safe)
    return skillsCol.orderBy('createdAt', descending: true).snapshots();
  }

  Future<void> addSkill(Map<String, dynamic> data) async {
    await skillsCol.add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteSkill(String id) async {
    await skillsCol.doc(id).delete();
  }
// ---------- LANGUAGES ----------
  DocumentReference<Map<String, dynamic>> get languagesMainDoc =>
      _db.collection('users').doc(uid).collection('portfolio').doc('languages');

  Future<void> saveMotherTongue(String motherTongue) async {
    await languagesMainDoc.set({
      'motherTongue': motherTongue.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchLanguagesMain() {
    return languagesMainDoc.snapshots();
  }

// Other languages list
  CollectionReference<Map<String, dynamic>> get otherLanguagesCol =>
      _db.collection('users').doc(uid).collection('portfolio').doc('languages').collection('items');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchOtherLanguages() {
    return otherLanguagesCol.snapshots();
  }

  Future<void> addOtherLanguage(Map<String, dynamic> data) async {
    await otherLanguagesCol.add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteOtherLanguage(String id) async {
    await otherLanguagesCol.doc(id).delete();
  }
// ---------- UPDATE helpers ----------
  Future<void> updateEducation(String id, Map<String, dynamic> data) async {
    await educationCol.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateExperience(String id, Map<String, dynamic> data) async {
    await experienceCol.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateProject(String id, Map<String, dynamic> data) async {
    await projectsCol.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateSkill(String id, Map<String, dynamic> data) async {
    await skillsCol.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateOtherLanguage(String id, Map<String, dynamic> data) async {
    await otherLanguagesCol.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _deleteCollectionDocs(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    final snapshot = await collection.get();
    for (final doc in snapshot.docs) {
      await doc.reference.delete();
    }
  }


}
