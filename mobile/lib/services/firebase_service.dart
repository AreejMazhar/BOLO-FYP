import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/child_model.dart';
import '../models/parent_model.dart';
import '../models/progress_model.dart';
import '../models/session_model.dart';
import '../models/vocabulary_model.dart';

/// Firestore access. Paths match firebase/firestore.rules and docs/database_schema.md.
class FirebaseService {
  FirebaseService(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> userDoc(String uid) => _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> childrenCol(String uid) => userDoc(uid).collection('children');
  DocumentReference<Map<String, dynamic>> childDoc(String uid, String childId) => childrenCol(uid).doc(childId);
  CollectionReference<Map<String, dynamic>> sessionsCol(String uid, String childId) =>
      childDoc(uid, childId).collection('activitySessions');
  CollectionReference<Map<String, dynamic>> adaptiveCol(String uid, String childId) =>
      childDoc(uid, childId).collection('adaptiveState');

  // ---------- parent ----------
  Stream<ParentProfile?> watchParent(String uid) => userDoc(uid).snapshots().map(
        (s) => s.exists ? ParentProfile.fromMap(uid, s.data()!) : null,
      );

  Future<void> saveParent(ParentProfile p) => userDoc(p.uid).set({
        ...p.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> setActiveChild(String uid, String childId) =>
      userDoc(uid).set({'activeChildId': childId, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));

  // ---------- children ----------
  Stream<List<ChildProfile>> watchChildren(String uid) => childrenCol(uid).snapshots().map(
        (q) => q.docs.map((d) => ChildProfile.fromMap(d.id, d.data())).toList()..sort((a, b) => a.name.compareTo(b.name)),
      );

  Future<String> createChild(String uid, ChildProfile c) async {
    final ref = childrenCol(uid).doc();
    await ref.set({
      ...c.toMap(),
      'totalStars': 0,
      'badges': <String>[],
      'completedStages': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> updateChild(String uid, ChildProfile c) => childDoc(uid, c.childId).update({
        'name': c.name,
        'age': c.age,
        'avatar': c.avatar,
        'dateOfBirth': c.dateOfBirth,
        'dailyGoal': c.dailyGoal,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> markStageCompleted(String uid, String childId, String stageId) => childDoc(uid, childId).update({
        'completedStages': FieldValue.arrayUnion([stageId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> setDatasetConsent(String uid, String childId, bool granted) async {
    await childDoc(uid, childId).update({'datasetConsent': granted, 'updatedAt': FieldValue.serverTimestamp()});
    await recordConsent(uid, childId, 'dataset_recording_retention', granted);
  }

  Future<void> recordConsent(String uid, String? childId, String type, bool granted) =>
      _db.collection('consentRecords').add({
        'parentUid': uid,
        'childId': childId,
        'consentType': type,
        'granted': granted,
        'policyVersion': '1.0',
        'recordedAt': FieldValue.serverTimestamp(),
      });

  // ---------- sessions ----------
  Stream<List<ActivitySession>> watchSessions(String uid, String childId) =>
      sessionsCol(uid, childId).orderBy('createdAt').snapshots().map(
            (q) => q.docs.map((d) => ActivitySession.fromMap(d.data())).toList(),
          );

  /// Idempotent offline write: the session id is the client attempt id, and stars are only
  /// added if the session document did not already exist (prevents duplicate rewards).
  Future<({bool created, int totalStars})> writeSessionOnce(String uid, ActivitySession s) {
    final child = childDoc(uid, s.childId);
    final sess = sessionsCol(uid, s.childId).doc(s.sessionId);
    return _db.runTransaction((tx) async {
      final existing = await tx.get(sess);
      final childSnap = await tx.get(child);
      final current = ((childSnap.data()?['totalStars'] ?? 0) as num).toInt();
      if (existing.exists) return (created: false, totalStars: current);
      tx.set(sess, s.toFirestore(source: 'app_offline'));
      tx.update(child, {'totalStars': current + s.starsAwarded, 'updatedAt': FieldValue.serverTimestamp()});
      return (created: true, totalStars: current + s.starsAwarded);
    });
  }

  Future<void> addBadges(String uid, String childId, List<String> badges) {
    if (badges.isEmpty) return Future.value();
    return childDoc(uid, childId).update({'badges': FieldValue.arrayUnion(badges)});
  }

  // ---------- adaptive ----------
  Stream<List<AdaptiveState>> watchAdaptive(String uid, String childId) => adaptiveCol(uid, childId).snapshots().map(
        (q) => q.docs.map((d) => AdaptiveState.fromMap(d.data())).toList(),
      );

  Future<void> saveAdaptive(String uid, String childId, AdaptiveState s) =>
      adaptiveCol(uid, childId).doc(s.targetId).set(s.toMap());

  // ---------- content ----------
  Future<({List<ContentCategory> categories, List<VocabularyTarget> targets})> fetchRemoteContent() async {
    final cats = await _db.collection('contentCategories').get();
    final targets = await _db.collection('vocabularyTargets').get();
    return (
      categories: cats.docs.map((d) => ContentCategory.fromMap(d.data())).toList(),
      targets: targets.docs.map((d) => VocabularyTarget.fromMap(d.data())).toList(),
    );
  }

  // ---------- deletion ----------
  Future<void> resetChildProgress(String uid, String childId) async {
    for (final col in ['activitySessions', 'adaptiveState', 'targetProgress', 'rewards']) {
      final docs = await childDoc(uid, childId).collection(col).get();
      for (final d in docs.docs) {
        await d.reference.delete();
      }
    }
    // Stars can only grow under the security rules, so a reset replaces the profile document.
    final snap = await childDoc(uid, childId).get();
    final data = Map<String, dynamic>.from(snap.data() ?? {});
    await childDoc(uid, childId).delete();
    await childDoc(uid, childId).set({
      ...data,
      'totalStars': 0,
      'badges': <String>[],
      'completedStages': <String>[],
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteChild(String uid, String childId) async {
    for (final col in ['activitySessions', 'adaptiveState', 'targetProgress', 'rewards']) {
      final docs = await childDoc(uid, childId).collection(col).get();
      for (final d in docs.docs) {
        await d.reference.delete();
      }
    }
    await childDoc(uid, childId).delete();
  }

  Future<void> deleteAllParentData(String uid) async {
    final kids = await childrenCol(uid).get();
    for (final k in kids.docs) {
      await deleteChild(uid, k.id);
    }
    await userDoc(uid).delete();
  }
}
