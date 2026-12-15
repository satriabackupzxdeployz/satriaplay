import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/anime_models.dart';
import '../models/user_profile_models.dart';

/// Cloud Firestore service layer for Omnime user profile, saved anime,
/// continue-watching progress, and completed watch history.
class UserProfileRepository {
  UserProfileRepository();

  final Set<String> _verifiedUserDocs = <String>{};

  bool get isReady => Firebase.apps.isNotEmpty;

  FirebaseFirestore? get _db => isReady ? FirebaseFirestore.instance : null;

  DocumentReference<Map<String, dynamic>>? _userDoc(String uid) =>
      _db?.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>>? _savedCol(String uid) =>
      _userDoc(uid)?.collection('saved');

  CollectionReference<Map<String, dynamic>>? _progressCol(String uid) =>
      _userDoc(uid)?.collection('watch_progress');

  CollectionReference<Map<String, dynamic>>? _historyCol(String uid) =>
      _userDoc(uid)?.collection('watch_history');

  /// Sanitizes an anime/document identifier so `/` or `..` can never create
  /// multi-segment Firestore paths or throw `ArgumentError`.
  static String safeDocId(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final sanitized = trimmed
        .replaceAll('/', '_')
        .replaceAll('..', '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return sanitized.length > 200 ? sanitized.substring(0, 200) : sanitized;
  }

  static String _clampRequiredText(String? raw, int maxLen, String fallback) {
    final trimmed = raw?.trim() ?? '';
    final effective = trimmed.isEmpty ? fallback : trimmed;
    return effective.length > maxLen ? effective.substring(0, maxLen) : effective;
  }

  /// Ensures URLs written to Firestore strictly use HTTPS without whitespace
  /// (matching `firestore.rules` `isValidUrl` and Android `cleartextTrafficPermitted="false"`).
  static String? _sanitizeHttpsUrl(String? rawUrl) {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.length > 2048 || trimmed.contains(RegExp(r'\s'))) return null;
    if (!trimmed.startsWith('https://')) return null;
    return trimmed;
  }

  /// Ensures `users/{uid}` exists and keeps basic Google profile metadata fresh.
  Future<void> ensureUserDocument(User user) async {
    final docRef = _userDoc(user.uid);
    if (docRef == null) return;

    final photo = _sanitizeHttpsUrl(normalizeGooglePhotoUrl(user.photoURL));
    final displayName = _clampRequiredText(
      user.displayName,
      120,
      'Pengguna SatriaPlay',
    );
    final email = user.email?.trim() ?? '';

    try {
      final snap = await docRef.get();
      if (!snap.exists) {
        await docRef.set(<String, dynamic>{
          'uid': user.uid,
          'displayName': displayName,
          'email': email,
          'photoUrl': photo,
          'provider': 'google',
          'totalWatchMinutes': 0,
          'watchedCount': 0,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await docRef.set(<String, dynamic>{
          'uid': user.uid,
          'displayName': displayName,
          'email': email,
          'photoUrl': photo,
          'provider': 'google',
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      _verifiedUserDocs.add(user.uid);
    } catch (_) {
      // Gracefully ignore if offline or Firestore rules/database are still being provisioned.
    }
  }

  /// Ensures `users/{uid}` exists with all Firestore-required profile fields
  /// before any WriteBatch increments `totalWatchMinutes` or `watchedCount`.
  /// Prevents `allow create` PERMISSION_DENIED failures that would abort the
  /// entire batch and lose watch progress / history.
  Future<bool> _ensureUserDocExistsForCounterUpdate(String uid) async {
    if (_verifiedUserDocs.contains(uid)) return true;
    final docRef = _userDoc(uid);
    if (docRef == null) return false;
    try {
      final snap = await docRef.get();
      if (snap.exists) {
        _verifiedUserDocs.add(uid);
        return true;
      }
      final currentUser =
          isReady ? FirebaseAuth.instance.currentUser : null;
      final matchesAuth = currentUser != null && currentUser.uid == uid;
      final displayName = matchesAuth
          ? _clampRequiredText(currentUser.displayName, 120, 'Pengguna SatriaPlay')
          : 'Pengguna SatriaPlay';
      final email = matchesAuth ? (currentUser.email?.trim() ?? '') : '';
      final photo = matchesAuth
          ? _sanitizeHttpsUrl(normalizeGooglePhotoUrl(currentUser.photoURL))
          : null;
      await docRef.set(<String, dynamic>{
        'uid': uid,
        'displayName': displayName,
        'email': email,
        'photoUrl': photo,
        'provider': 'google',
        'totalWatchMinutes': 0,
        'watchedCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _verifiedUserDocs.add(uid);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Real-time stream of aggregate user stats from `users/{uid}`.
  Stream<UserProfileStats?> watchUserStats(String uid) {
    final docRef = _userDoc(uid);
    if (docRef == null) return Stream<UserProfileStats?>.value(null);

    return docRef
        .snapshots()
        .map((snap) => snap.exists ? UserProfileStats.fromFirestore(snap) : null)
        .handleError((_) {});
  }

  /// Real-time stream of bookmarked anime from `users/{uid}/saved`.
  Stream<List<SavedAnimeEntry>> watchSavedAnime(String uid) {
    final col = _savedCol(uid);
    if (col == null) {
      return Stream<List<SavedAnimeEntry>>.value(const <SavedAnimeEntry>[]);
    }

    return col.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map(SavedAnimeEntry.fromFirestore)
          .toList(growable: false);
      list.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return list;
    }).handleError((_) {});
  }

  static const int maxContinueWatchingItems = 10;

  /// Real-time stream of continue-watching items from `users/{uid}/watch_progress`,
  /// capped to the 10 most recently watched titles.
  Stream<List<WatchProgressEntry>> watchContinueWatching(String uid) {
    final col = _progressCol(uid);
    if (col == null) {
      return Stream<List<WatchProgressEntry>>.value(
        const <WatchProgressEntry>[],
      );
    }

    return col.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map(WatchProgressEntry.fromFirestore)
          .toList(growable: false);
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list.take(maxContinueWatchingItems).toList(growable: false);
    }).handleError((_) {});
  }

  /// Real-time stream of completed watch history from `users/{uid}/watch_history`.
  Stream<List<WatchHistoryEntry>> watchHistory(String uid) {
    final col = _historyCol(uid);
    if (col == null) {
      return Stream<List<WatchHistoryEntry>>.value(const <WatchHistoryEntry>[]);
    }

    return col.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map(WatchHistoryEntry.fromFirestore)
          .toList(growable: false);
      list.sort((a, b) => b.watchedAt.compareTo(a.watchedAt));
      return list.take(25).toList(growable: false);
    }).handleError((_) {});
  }

  /// Toggles an anime inside `users/{uid}/saved/{animeId}`.
  /// Returns `true` if now saved, `false` if removed.
  Future<bool> toggleSavedAnime(String uid, AnimeItem item) async {
    final col = _savedCol(uid);
    final docId = safeDocId(item.id);
    if (col == null || docId.isEmpty) return false;

    final docRef = col.doc(docId);
    final snap = await docRef.get();
    if (snap.exists) {
      await docRef.delete();
      return false;
    }

    final entry = SavedAnimeEntry.fromAnimeItem(item);
    final data = entry.toFirestore()
      ..['id'] = docId
      ..['posterUrl'] = _sanitizeHttpsUrl(entry.posterUrl);
    await docRef.set(data);
    return true;
  }

  Future<void> removeSavedAnime(String uid, String animeId) async {
    final col = _savedCol(uid);
    final docId = safeDocId(animeId);
    if (col == null || docId.isEmpty) return;
    await col.doc(docId).delete();
  }

  /// Saves active playback progress to `users/{uid}/watch_progress/{animeId}`
  /// and optionally increments aggregate `totalWatchMinutes` on `users/{uid}`.
  Future<void> saveWatchProgress({
    required String uid,
    required WatchProgressEntry entry,
    int deltaWatchedMinutes = 0,
  }) async {
    final db = _db;
    final col = _progressCol(uid);
    final userDoc = _userDoc(uid);
    final docId = safeDocId(entry.animeId);
    if (col == null || docId.isEmpty) return;

    final safeDuration = entry.durationSeconds.clamp(1, 86400);
    final safePosition = entry.positionSeconds.clamp(0, safeDuration);
    final safeDelta = deltaWatchedMinutes.clamp(0, 1440);
    final safeEp = entry.episodeNumber.clamp(0, 100000);
    final progressData = entry.toFirestore()
      ..['animeId'] = docId
      ..['title'] = _clampRequiredText(entry.title, 300, 'Tanpa Judul')
      ..['posterUrl'] = _sanitizeHttpsUrl(entry.posterUrl)
      ..['bannerUrl'] = _sanitizeHttpsUrl(entry.bannerUrl)
      ..['episodeNumber'] = safeEp
      ..['episodeLabel'] = _clampRequiredText(
        entry.episodeLabel,
        100,
        safeEp > 0 ? 'EP $safeEp' : 'Movie',
      )
      ..['durationSeconds'] = safeDuration
      ..['positionSeconds'] = safePosition;

    if (safeDelta > 0 && db != null && userDoc != null) {
      final userDocReady = await _ensureUserDocExistsForCounterUpdate(uid);
      if (userDocReady) {
        try {
          final batch = db.batch();
          batch.set(col.doc(docId), progressData);
          batch.update(userDoc, <String, dynamic>{
            'totalWatchMinutes': FieldValue.increment(safeDelta),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          await batch.commit();
          unawaited(_pruneExcessContinueWatching(uid));
          return;
        } on FirebaseException catch (e) {
          if (e.code == 'not-found') {
            _verifiedUserDocs.remove(uid);
            final recreated = await _ensureUserDocExistsForCounterUpdate(uid);
            if (recreated) {
              final retryBatch = db.batch();
              retryBatch.set(col.doc(docId), progressData);
              retryBatch.update(userDoc, <String, dynamic>{
                'totalWatchMinutes': FieldValue.increment(safeDelta),
                'updatedAt': FieldValue.serverTimestamp(),
              });
              await retryBatch.commit();
              unawaited(_pruneExcessContinueWatching(uid));
              return;
            }
          } else {
            rethrow;
          }
        }
      }
    }

    await col.doc(docId).set(progressData);
    unawaited(_pruneExcessContinueWatching(uid));
  }

  /// Keeps only the 10 most recent entries in `users/{uid}/watch_progress`.
  Future<void> _pruneExcessContinueWatching(String uid) async {
    final db = _db;
    final col = _progressCol(uid);
    if (db == null || col == null) return;
    try {
      final snap = await col.get();
      if (snap.docs.length <= maxContinueWatchingItems) return;
      final ordered = snap.docs
          .map((doc) => (doc: doc, entry: WatchProgressEntry.fromFirestore(doc)))
          .toList(growable: false)
        ..sort((a, b) => b.entry.updatedAt.compareTo(a.entry.updatedAt));
      final staleRefs = ordered
          .skip(maxContinueWatchingItems)
          .map((item) => item.doc.reference)
          .toList(growable: false);
      if (staleRefs.isNotEmpty) {
        await _deleteReferencesInChunks(db, staleRefs);
      }
    } catch (_) {
      // Best-effort pruning; stream already caps to 10 items.
    }
  }

  /// Marks an episode as completed, records history, clears active progress,
  /// and atomically increments `watchedCount` + `totalWatchMinutes`.
  Future<void> recordCompletedEpisode({
    required String uid,
    required String animeId,
    required String title,
    String? posterUrl,
    required int episodeNumber,
    required String episodeLabel,
    int watchedMinutes = 24,
  }) async {
    final db = _db;
    final userDoc = _userDoc(uid);
    final historyCol = _historyCol(uid);
    final progressCol = _progressCol(uid);
    final docId = safeDocId(animeId);
    if (db == null ||
        userDoc == null ||
        historyCol == null ||
        progressCol == null ||
        docId.isEmpty) {
      return;
    }

    final safeEp = episodeNumber.clamp(0, 100000);
    final safeMinutes = watchedMinutes.clamp(0, 1440);
    final userDocReady = await _ensureUserDocExistsForCounterUpdate(uid);
    final rawHistoryId = '${docId}_ep_$safeEp';
    final historyId = rawHistoryId.length > 200
        ? rawHistoryId.substring(0, 200)
        : rawHistoryId;
    final historyDoc = historyCol.doc(historyId);
    final historyPayload = <String, dynamic>{
      'animeId': docId,
      'title': _clampRequiredText(title, 300, 'Tanpa Judul'),
      'posterUrl': _sanitizeHttpsUrl(posterUrl),
      'episodeNumber': safeEp,
      'episodeLabel': _clampRequiredText(
        episodeLabel,
        100,
        safeEp > 0 ? 'Ep $safeEp' : 'Movie',
      ),
      'watchedMinutes': safeMinutes,
      'watchedAt': FieldValue.serverTimestamp(),
    };

    Future<void> commitCompletion({required bool includeUserStats}) async {
      final batch = db.batch();
      batch.set(historyDoc, historyPayload);
      batch.delete(progressCol.doc(docId));
      if (includeUserStats) {
        batch.update(userDoc, <String, dynamic>{
          'watchedCount': FieldValue.increment(1),
          'totalWatchMinutes': FieldValue.increment(safeMinutes),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }

    try {
      await commitCompletion(includeUserStats: userDocReady);
    } on FirebaseException catch (e) {
      if (userDocReady && e.code == 'not-found') {
        _verifiedUserDocs.remove(uid);
        final recreated = await _ensureUserDocExistsForCounterUpdate(uid);
        await commitCompletion(includeUserStats: recreated);
      } else {
        rethrow;
      }
    }
  }

  /// Deletes an arbitrarily large list of Firestore documents in chunks of
  /// <= 450 operations so `WriteBatch`'s 500-op hard limit is never exceeded.
  Future<void> _deleteReferencesInChunks(
    FirebaseFirestore db,
    List<DocumentReference<Map<String, dynamic>>> refs,
  ) async {
    const chunkSize = 450;
    for (var i = 0; i < refs.length; i += chunkSize) {
      final end = (i + chunkSize < refs.length) ? i + chunkSize : refs.length;
      final batch = db.batch();
      for (var j = i; j < end; j++) {
        batch.delete(refs[j]);
      }
      await batch.commit();
    }
  }

  /// Clears both `watch_progress` and `watch_history` for the user.
  Future<void> clearWatchHistory(String uid) async {
    final db = _db;
    final progressCol = _progressCol(uid);
    final historyCol = _historyCol(uid);
    if (db == null || progressCol == null || historyCol == null) return;

    final progressSnap = await progressCol.get();
    final historySnap = await historyCol.get();
    final allRefs = <DocumentReference<Map<String, dynamic>>>[
      for (final doc in progressSnap.docs) doc.reference,
      for (final doc in historySnap.docs) doc.reference,
    ];
    if (allRefs.isEmpty) return;
    await _deleteReferencesInChunks(db, allRefs);
  }

  /// Clears all bookmarked anime in `users/{uid}/saved`.
  Future<void> clearSavedAnime(String uid) async {
    final db = _db;
    final savedCol = _savedCol(uid);
    if (db == null || savedCol == null) return;

    final snap = await savedCol.get();
    if (snap.docs.isEmpty) return;
    await _deleteReferencesInChunks(
      db,
      snap.docs.map((d) => d.reference).toList(growable: false),
    );
  }
}
