import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../firebase_options.dart';
import '../config/app_config.dart';

class AuthNotConfiguredException implements Exception {
  const AuthNotConfiguredException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthService {
  static const Duration _tokenCacheTtl = Duration(minutes: 4);

  bool _googleInitialized = false;
  String? _cachedToken;
  String? _cachedTokenUid;
  DateTime? _cachedTokenAt;

  bool get isFirebaseReady => Firebase.apps.isNotEmpty;

  FirebaseAuth? get _auth => isFirebaseReady ? FirebaseAuth.instance : null;

  User? get currentUser => _auth?.currentUser;

  Stream<User?> authStateChanges() {
    final auth = _auth;
    if (auth == null) {
      return Stream<User?>.value(null);
    }
    return auth.authStateChanges();
  }

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    final resolvedServerClientId = AppConfig.googleServerClientId.isNotEmpty
        ? AppConfig.googleServerClientId
        : DefaultFirebaseOptions.webClientId;
    await GoogleSignIn.instance.initialize(
      serverClientId: resolvedServerClientId,
    );
    _googleInitialized = true;
  }

  Future<UserCredential> signInWithGoogle() async {
    final auth = _auth;
    if (auth == null) {
      throw const AuthNotConfiguredException(
        'Firebase belum dikonfigurasi. Tambahkan android/app/google-services.json dan Web Client ID terlebih dahulu.',
      );
    }

    await _ensureGoogleInitialized();
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const AuthNotConfiguredException(
        'Google ID token tidak tersedia. Pastikan GOOGLE_SERVER_CLIENT_ID / google-services.json sudah benar.',
      );
    }

    final authz = await account.authorizationClient.authorizationForScopes(
      const <String>['email', 'profile'],
    );

    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
      accessToken: authz?.accessToken,
    );
    return auth.signInWithCredential(credential);
  }

  static bool isGoogleAuthenticatedUser(User? user) {
    if (user == null || user.isAnonymous) return false;
    return user.providerData.any((info) => info.providerId == 'google.com');
  }

  Future<String?> getIdToken({bool forceRefresh = false}) async {
    final user = _auth?.currentUser;
    if (!isGoogleAuthenticatedUser(user)) {
      _cachedToken = null;
      _cachedTokenUid = null;
      _cachedTokenAt = null;
      return null;
    }
    final verifiedUser = user!;

    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedToken != null &&
        _cachedTokenUid == verifiedUser.uid &&
        _cachedTokenAt != null &&
        now.difference(_cachedTokenAt!) < _tokenCacheTtl) {
      return _cachedToken;
    }

    final token = await verifiedUser.getIdToken(forceRefresh);
    if (token != null && token.isNotEmpty) {
      _cachedToken = token;
      _cachedTokenUid = verifiedUser.uid;
      _cachedTokenAt = DateTime.now();
    }
    return token;
  }

  Future<void> signOut() async {
    _cachedToken = null;
    _cachedTokenUid = null;
    _cachedTokenAt = null;
    final auth = _auth;
    if (isFirebaseReady) {
      try {
        await _ensureGoogleInitialized();
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Ignore if Google Sign-In is unavailable in headless/offline contexts.
      }
    }
    if (auth != null) {
      await auth.signOut();
    }
  }
}

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});
