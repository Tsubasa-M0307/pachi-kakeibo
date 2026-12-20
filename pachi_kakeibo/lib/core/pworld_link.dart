import 'package:url_launcher/url_launcher.dart';

/// P-WORLD のトップページ。
///
/// P-WORLD の利用規約では許可のないデータ収集やプログラムからのアクセスが
/// 禁止されているため、アプリからは取得せず、ブラウザで開くだけにする。
/// (規約上、許可なくリンクできるのはトップページのみ)
final pWorldTopUri = Uri.parse('https://www.p-world.co.jp/');

Future<bool> openPWorld() =>
    launchUrl(pWorldTopUri, mode: LaunchMode.externalApplication);
