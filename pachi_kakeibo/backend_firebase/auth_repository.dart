/// 認証状態を表すシンプルなモデル(Firebase非依存)
class AppUser {
  final String uid;
  final String? email;
  final String? displayName;

  const AppUser({
    required this.uid,
    this.email,
    this.displayName,
  });
}

/// 認証リポジトリの抽象インターフェース
abstract class AuthRepository {
  /// 現在のログイン状態を監視する。未ログイン時はnullを流す。
  Stream<AppUser?> watchAuthState();

  /// 現在ログイン中のユーザー(未ログインならnull)
  AppUser? get currentUser;

  /// メールアドレス・パスワードでログインする
  Future<AppUser> signInWithEmail(String email, String password);

  /// メールアドレス・パスワードで新規登録する
  Future<AppUser> signUpWithEmail(String email, String password);

  /// Googleアカウントでログインする
  Future<AppUser> signInWithGoogle();

  /// ログアウトする
  Future<void> signOut();
}
