import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';

const defaultServer = 'https://ipo.hotelbilling.in';

/// Who is signed in, and where the server is. Survives app restarts.
class Session extends ChangeNotifier {
  final _secure = const FlutterSecureStorage();

  bool ready = false;
  Map<String, dynamic>? user;
  String server = defaultServer;

  bool get signedIn => user != null && Api.instance.token != null;

  Future<void> start() async {
    final prefs = await SharedPreferences.getInstance();
    server = prefs.getString('server') ?? defaultServer;
    Api.instance.baseUrl = server;
    Api.instance.onUnauthorized = _expired;

    final token = await _secure.read(key: 'token');
    if (token != null) {
      Api.instance.token = token;
      try {
        user = (await Api.instance.get('me'))['user'] as Map<String, dynamic>;
      } on ApiException catch (e) {
        if (e.status == 401) Api.instance.token = null;
        // Offline at start-up: keep the token, the screens will show their own error.
        if (e.status != 401) user = {'name': prefs.getString('name') ?? 'Admin', 'email': ''};
      }
    }
    ready = true;
    notifyListeners();
  }

  Future<void> signIn(String serverUrl, String email, String password) async {
    final cleaned = serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    Api.instance.baseUrl = cleaned;
    final res = await Api.instance.post('login', {'email': email.trim(), 'password': password, 'device': 'IPO app'});
    Api.instance.token = res['token'] as String;
    user = res['user'] as Map<String, dynamic>;
    server = cleaned;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server', cleaned);
    await prefs.setString('name', '${user!['name']}');
    await _secure.write(key: 'token', value: Api.instance.token);
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await Api.instance.post('logout');
    } catch (_) {}
    await _clear();
  }

  void _expired() {
    _clear();
  }

  Future<void> _clear() async {
    Api.instance.token = null;
    user = null;
    await _secure.delete(key: 'token');
    notifyListeners();
  }
}

/// Dev conveniences, filled in at build time with --dart-define (never stored in the source):
/// flutter build apk --debug --dart-define=DEV_SERVER=http://192.168.1.5:8000 --dart-define=DEV_EMAIL=you@example.com
const devServer = String.fromEnvironment('DEV_SERVER');
const devEmail = String.fromEnvironment('DEV_EMAIL');
const devPassword = String.fromEnvironment('DEV_PASSWORD');
