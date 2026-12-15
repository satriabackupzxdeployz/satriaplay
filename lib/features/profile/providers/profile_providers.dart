import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/user_profile_repository.dart';
import '../../../core/models/user_profile_models.dart';

final userProfileRepositoryProvider = Provider<UserProfileRepository>((ref) {
  return UserProfileRepository();
});

/// Watches only the authenticated UID so profile streams rebind solely on login/logout.
final _profileUidProvider = Provider<String?>((ref) {
  final asyncUser = ref.watch(authStateProvider);
  final user = asyncUser.value ?? ref.read(authServiceProvider).currentUser;
  return user?.uid;
});

/// Ensures the user's Firestore profile document exists whenever a Google session is active.
final userProfileBootstrapProvider = FutureProvider<void>((ref) async {
  final asyncUser = ref.watch(authStateProvider);
  final user = asyncUser.value ?? ref.read(authServiceProvider).currentUser;
  if (user == null) return;
  await ref.read(userProfileRepositoryProvider).ensureUserDocument(user);
});

final userProfileStatsProvider = StreamProvider<UserProfileStats?>((ref) {
  final uid = ref.watch(_profileUidProvider);
  if (uid == null) return Stream<UserProfileStats?>.value(null);
  ref.watch(userProfileBootstrapProvider);
  return ref.watch(userProfileRepositoryProvider).watchUserStats(uid);
});

final savedAnimeProvider = StreamProvider<List<SavedAnimeEntry>>((ref) {
  final uid = ref.watch(_profileUidProvider);
  if (uid == null) {
    return Stream<List<SavedAnimeEntry>>.value(const <SavedAnimeEntry>[]);
  }
  return ref.watch(userProfileRepositoryProvider).watchSavedAnime(uid);
});

final continueWatchingProvider = StreamProvider<List<WatchProgressEntry>>((ref) {
  final uid = ref.watch(_profileUidProvider);
  if (uid == null) {
    return Stream<List<WatchProgressEntry>>.value(
      const <WatchProgressEntry>[],
    );
  }
  return ref.watch(userProfileRepositoryProvider).watchContinueWatching(uid);
});

final watchHistoryProvider = StreamProvider<List<WatchHistoryEntry>>((ref) {
  final uid = ref.watch(_profileUidProvider);
  if (uid == null) {
    return Stream<List<WatchHistoryEntry>>.value(const <WatchHistoryEntry>[]);
  }
  return ref.watch(userProfileRepositoryProvider).watchHistory(uid);
});

final isAnimeSavedProvider = Provider.family<bool, String>((ref, animeId) {
  final saved = ref.watch(savedAnimeProvider).value ?? const <SavedAnimeEntry>[];
  return saved.any((item) => item.id == animeId);
});
