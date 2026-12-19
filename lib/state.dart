import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'github.dart';

class AppState extends ChangeNotifier {
  static const _store = FlutterSecureStorage();
  GitHub? gh;
  Map<String, dynamic>? user;
  bool get loggedIn => gh != null && user != null;
  String get login => (user?['login'] ?? '') as String;

  Future<void> load() async {
    try {
      final t = await _store.read(key: 'token');
      if (t != null) await signIn(t, save: false);
    } catch (_) {}
  }

  Future<void> signIn(String token, {bool save = true}) async {
    final g = GitHub(token);
    final u = await g.user();
    gh = g;
    user = u;
    if (save) await _store.write(key: 'token', value: token);
    notifyListeners();
  }

  Future<void> signOut() async {
    gh = null;
    user = null;
    try {
      await _store.delete(key: 'token');
    } catch (_) {}
    notifyListeners();
  }
}

final app = AppState();
