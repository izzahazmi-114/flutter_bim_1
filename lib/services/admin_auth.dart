import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account.dart';

/// Admin login (Supabase Auth). Usernames are emails without "@bim.app",
/// e.g. "adminbim" → adminbim@bim.app.
class AdminAuth extends ChangeNotifier {
  AdminAuth._() {
    // Also fires once with the saved session, so a logged-in admin stays in.
    _client.auth.onAuthStateChange.listen((_) => _checkAdmin());
  }

  static final AdminAuth instance = AdminAuth._();

  static const emailDomain = 'bim.app';

  final _client = Supabase.instance.client;

  bool _isAdmin = false;
  bool get isAdmin => _isAdmin;

  String? get email => _client.auth.currentUser?.email;

  Future<void> signIn(String username, String password) async {
    final name = username.trim();
    final email = name.contains('@') ? name : '$name@$emailDomain';
    await _client.auth.signInWithPassword(email: email, password: password);
    await _checkAdmin();
    if (!_isAdmin) {
      await signOut();
      throw const AuthException('This account is not an admin.');
    }
  }

  /// Admins are learners too, so this also saves their progress first.
  Future<void> signOut() => Account.instance.signOut();

  Future<void> _checkAdmin() async {
    final user = _client.auth.currentUser;
    var admin = false;
    if (user != null) {
      try {
        // RLS only lets users see their own row in `admins`.
        final rows = await _client.from('admins').select('user_id').eq('user_id', user.id);
        admin = rows.isNotEmpty;
      } catch (e) {
        debugPrint('AdminAuth: could not check admin ($e)');
      }
    }
    if (admin != _isAdmin) {
      _isAdmin = admin;
      notifyListeners();
    }
  }
}
