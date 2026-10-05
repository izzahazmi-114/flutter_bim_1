import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/admin_auth.dart';
import 'manage_signs_screen.dart';
import 'manage_speed_run_words_screen.dart';
import 'record_samples_screen.dart';

/// Admin area: login form, then admin tools.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AdminAuth.instance;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: auth.isAdmin ? const _AdminHome() : const _LoginForm(),
      ),
    );
  }
}

class _AdminHome extends StatelessWidget {
  const _AdminHome();

  @override
  Widget build(BuildContext context) {
    final auth = AdminAuth.instance;
    return ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.admin_panel_settings_outlined),
          title: const Text('Signed in'),
          subtitle: Text(auth.email ?? ''),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.edit_note),
          title: const Text('Manage signs'),
          subtitle: const Text('Add, edit, publish and delete dictionary words'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ManageSignsScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.bolt_rounded),
          title: const Text('Speed Run words'),
          subtitle: const Text('Choose the words players read in the fingerspelling Speed Run'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ManageSpeedRunWordsScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.fiber_manual_record_outlined),
          title: const Text('Record training samples'),
          subtitle: const Text('Capture hand shapes for a sign to retrain the model'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecordSamplesScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          onTap: auth.signOut,
        ),
      ],
    );
  }
}

class _LoginForm extends StatefulWidget {
  const _LoginForm();

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AdminAuth.instance.signIn(_username.text, _password.text);
    } on AuthException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not sign in. Check your internet connection.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          controller: _username,
          decoration: const InputDecoration(labelText: 'Username', border: OutlineInputBorder()),
          autocorrect: false,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder()),
          obscureText: true,
          onSubmitted: (_) => _submit(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Sign in'),
        ),
      ],
    );
  }
}
