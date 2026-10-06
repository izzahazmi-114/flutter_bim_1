import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'progress_sync.dart';

/// Learner login (Supabase Auth, email + password). Optional: guests can use
/// everything, an account just keeps their progress (see [ProgressSync]).
class Account extends ChangeNotifier {
  Account._() {
    _client?.auth.onAuthStateChange.listen((_) => notifyListeners());
  }

  static final Account instance = Account._();

  /// Null when Supabase isn't set up (widget tests): everyone is a guest.
  final SupabaseClient? _client = _tryClient();

  static SupabaseClient? _tryClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  SupabaseClient get _online => _client ?? Supabase.instance.client;

  User? get user => _client?.auth.currentUser;

  bool get signedIn => user != null;

  String? get email => user?.email;

  /// Name given at sign-up, else the part of the email before '@'.
  String get name {
    final saved = (user?.userMetadata?['name'] as String?)?.trim();
    if (saved != null && saved.isNotEmpty) return saved;
    return email?.split('@').first ?? 'Guest';
  }

  /// Public URL of the profile picture, or null.
  String? get avatarUrl => user?.userMetadata?['avatar_url'] as String?;

  static const _avatarBucket = 'avatars';

  /// Uploads [photo] as the profile picture (bucket from
  /// supabase/010_avatars.sql) and deletes the previous one.
  Future<void> setAvatar(XFile photo) async {
    final userId = user!.id;
    final png = photo.name.toLowerCase().endsWith('.png');
    // A new name each time, so phones don't keep showing the old cached picture.
    final path = '$userId/${DateTime.now().millisecondsSinceEpoch}.${png ? 'png' : 'jpg'}';
    final storage = _online.storage.from(_avatarBucket);
    await storage.uploadBinary(
      path,
      await photo.readAsBytes(),
      fileOptions: FileOptions(contentType: png ? 'image/png' : 'image/jpeg'),
    );
    await _saveAvatarUrl(storage.getPublicUrl(path));
    await _deleteAvatars(except: path);
  }

  Future<void> removeAvatar() async {
    await _saveAvatarUrl(null);
    await _deleteAvatars();
  }

  Future<void> _saveAvatarUrl(String? url) async {
    await _online.auth.updateUser(UserAttributes(data: {'avatar_url': url}));
    ProgressSync.instance.scheduleUpload(); // shows it on the leaderboard
    notifyListeners();
  }

  Future<void> _deleteAvatars({String? except}) async {
    try {
      final storage = _online.storage.from(_avatarBucket);
      final files = await storage.list(path: user!.id);
      final old = [for (final f in files) '${user!.id}/${f.name}'].where((p) => p != except).toList();
      if (old.isNotEmpty) await storage.remove(old);
    } catch (e) {
      debugPrint('Account: could not delete old pictures ($e)'); // harmless leftovers
    }
  }

  Future<void> signIn(String email, String password) =>
      _online.auth.signInWithPassword(email: email.trim(), password: password);

  /// Returns false if Supabase wants the email confirmed before the first
  /// login ("Confirm email" is on in Authentication → Sign In / Providers).
  Future<bool> signUp(String name, String email, String password) async {
    final res = await _online.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim()},
    );
    return res.session != null;
  }

  /// Saves any unsent progress, then logs out. The phone goes back to a
  /// fresh guest; the progress stays in the account.
  Future<void> signOut() async {
    await ProgressSync.instance.flush();
    await _online.auth.signOut();
  }
}
