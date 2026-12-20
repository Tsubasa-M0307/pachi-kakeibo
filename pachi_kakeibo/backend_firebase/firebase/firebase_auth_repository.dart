import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart' as mobile_gsi;
import 'package:google_sign_in_all_platforms/google_sign_in_all_platforms.dart'
    as desktop_gsi;

import '../repositories/auth_repository.dart';

/// Firebase Authentication を使った AuthRepository の実装。
///
/// Googleサインインについては、`google_sign_in` パッケージが
/// Windowsデスクトップを公式サポートしていないため、
/// - Android/iOS/Web: 公式 `google_sign_in` パッケージ
/// - Windows/Linux: `google_sign_in_all_platforms`(ブラウザ経由のOAuthフロー)
/// にプラットフォーム分岐している。
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    fb.FirebaseAuth? firebaseAuth,
    String? desktopGoogleClientId,
    String? desktopGoogleClientSecret,
  })  : _auth = firebaseAuth ?? fb.FirebaseAuth.instance,
        _desktopGoogleClientId = desktopGoogleClientId,
        _desktopGoogleClientSecret = desktopGoogleClientSecret;

  final fb.FirebaseAuth _auth;
  final String? _desktopGoogleClientId;
  final String? _desktopGoogleClientSecret;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux);

  AppUser _toAppUser(fb.User user) {
    return AppUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
    );
  }

  @override
  Stream<AppUser?> watchAuthState() {
    return _auth.authStateChanges().map(
          (user) => user == null ? null : _toAppUser(user),
        );
  }

  @override
  AppUser? get currentUser {
    final user = _auth.currentUser;
    return user == null ? null : _toAppUser(user);
  }

  @override
  Future<AppUser> signInWithEmail(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _toAppUser(credential.user!);
  }

  @override
  Future<AppUser> signUpWithEmail(String email, String password) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _toAppUser(credential.user!);
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    if (_isDesktop) {
      return _signInWithGoogleDesktop();
    }
    return _signInWithGoogleMobileOrWeb();
  }

  Future<AppUser> _signInWithGoogleMobileOrWeb() async {
    final googleSignIn = mobile_gsi.GoogleSignIn();
    final account = await googleSignIn.signIn();
    if (account == null) {
      throw Exception('Googleサインインがキャンセルされました');
    }
    final googleAuth = await account.authentication;
    final credential = fb.GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final userCredential = await _auth.signInWithCredential(credential);
    return _toAppUser(userCredential.user!);
  }

  Future<AppUser> _signInWithGoogleDesktop() async {
    if (_desktopGoogleClientId == null || _desktopGoogleClientSecret == null) {
      throw Exception(
        'Windows版でGoogleサインインを使うには、Google Cloud Console で'
        '発行したOAuthクライアントID/シークレットの設定が必要です。',
      );
    }
    final googleSignIn = desktop_gsi.GoogleSignIn(
      params: desktop_gsi.GoogleSignInParams(
        clientId: _desktopGoogleClientId,
        clientSecret: _desktopGoogleClientSecret,
        scopes: const ['openid', 'profile', 'email'],
      ),
    );
    final credentials = await googleSignIn.signIn();
    if (credentials == null) {
      throw Exception('Googleサインインがキャンセルされました');
    }
    final credential = fb.GoogleAuthProvider.credential(
      accessToken: credentials.accessToken,
      idToken: credentials.idToken,
    );
    final userCredential = await _auth.signInWithCredential(credential);
    return _toAppUser(userCredential.user!);
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
