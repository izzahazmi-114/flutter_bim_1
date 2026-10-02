import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/sign.dart';
import '../../models/sign_mode.dart';
import '../../services/sign_repository.dart';
import '../../widgets/sign_image.dart';

/// Add a sign ([row] null) or edit one. Pops with true when something changed.
class SignEditScreen extends StatefulWidget {
  const SignEditScreen({super.key, this.row});

  final Map<String, dynamic>? row;

  @override
  State<SignEditScreen> createState() => _SignEditScreenState();
}

class _SignEditScreenState extends State<SignEditScreen> {
  static const _bucket = 'sign-images';

  final _form = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.row?['label'] as String?);
  late final _malay = TextEditingController(text: widget.row?['malay'] as String?);
  late final _english = TextEditingController(text: widget.row?['english'] as String?);
  late final _description = TextEditingController(text: widget.row?['description'] as String?);
  late final _topic = TextEditingController(text: widget.row?['topic'] as String?);
  late final _sortOrder = TextEditingController(text: '${widget.row?['sort_order'] ?? 0}');
  late SignMode _mode = widget.row == null ? SignMode.word : SignMode.values.byName(widget.row!['category']);
  late bool _published = widget.row?['published'] as bool? ?? false;
  late bool _recognizable = widget.row?['recognizable'] as bool? ?? false;

  Uint8List? _newImage;
  String _newImageExt = 'jpg';
  bool _busy = false;
  String? _error;

  bool get _isNew => widget.row == null;

  SupabaseClient get _db => Supabase.instance.client;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 800, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final dot = file.name.lastIndexOf('.');
      setState(() {
        _newImage = bytes;
        _newImageExt = dot < 0 ? 'jpg' : file.name.substring(dot + 1).toLowerCase();
        _error = null;
      });
    } catch (e) {
      setState(() => _error = source == ImageSource.camera
          ? 'Could not open the camera. Allow camera access for BIM Sign in the phone settings. ($e)'
          : 'Could not open the gallery. ($e)');
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_isNew && _newImage == null) {
      setState(() => _error = 'Add a picture of the sign.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final label = _label.text.trim().toUpperCase();
    final oldImage = widget.row?['image_path'] as String?;
    String? uploaded;
    try {
      if (_newImage != null) {
        // New name every time, so phones don't keep showing a cached old picture.
        // Only a-z, 0-9 and _ in the name: spaces broke the picture's URL.
        final safe = label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
        uploaded = '${_mode.name}/${safe}_${DateTime.now().millisecondsSinceEpoch}.$_newImageExt';
        await _db.storage.from(_bucket).uploadBinary(
              uploaded,
              _newImage!,
              fileOptions: FileOptions(contentType: _newImageExt == 'png' ? 'image/png' : 'image/jpeg'),
            );
      }
      final values = {
        'malay': _malay.text.trim(),
        'english': _english.text.trim(),
        'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
        'topic': _topic.text.trim().isEmpty ? null : _topic.text.trim(),
        'sort_order': int.tryParse(_sortOrder.text.trim()) ?? 0,
        'published': _published,
        'recognizable': _recognizable,
        'image_path': ?uploaded,
      };
      if (_isNew) {
        await _db.from('signs').insert({...values, 'category': _mode.name, 'label': label});
      } else {
        await _db.from('signs').update(values).eq('id', widget.row!['id']);
        if (uploaded != null) await _removeImage(oldImage);
      }
      SignRepository.instance.refresh();
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (uploaded != null) await _removeImage(uploaded);
      setState(() {
        _busy = false;
        _error = e.code == '23505' ? '${_mode.title} "$label" already exists.' : e.message;
      });
    } catch (e) {
      if (uploaded != null) await _removeImage(uploaded);
      setState(() {
        _busy = false;
        _error = 'Could not save: $e';
      });
    }
  }

  Future<void> _delete() async {
    final label = widget.row!['label'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "$label"?'),
        content: const Text(
          'It disappears from the app for everyone. Recorded training samples are kept. '
          'To only hide it, turn off "Published" instead.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await _db.from('signs').delete().eq('id', widget.row!['id']);
      await _removeImage(widget.row!['image_path'] as String?);
      SignRepository.instance.refresh();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Could not delete: $e';
      });
    }
  }

  /// Best effort: bundled asset images and missing files are ignored.
  Future<void> _removeImage(String? path) async {
    if (path == null || path.startsWith('assets/')) return;
    try {
      await _db.storage.from(_bucket).remove([path]);
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final c in [_label, _malay, _english, _description, _topic, _sortOrder]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add sign' : 'Edit ${widget.row!['label']}'),
        actions: [
          if (!_isNew)
            IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _busy ? null : _delete),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ImageBox(
              newImage: _newImage,
              current: _isNew ? null : Sign.fromRow(widget.row!),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                    onPressed: _busy ? null : () => _pickImage(ImageSource.gallery),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Camera'),
                    onPressed: _busy ? null : () => _pickImage(ImageSource.camera),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<SignMode>(
              initialValue: _mode,
              decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
              items: [for (final m in SignMode.values) DropdownMenuItem(value: m, child: Text(m.title))],
              onChanged: _isNew ? (m) => setState(() => _mode = m!) : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _label,
              enabled: _isNew,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Label',
                hintText: 'e.g. RUMAH',
                border: const OutlineInputBorder(),
                // Used by the camera model and users' saved progress.
                helperText: _isNew ? 'Must match the training label exactly' : "Can't be changed after creating",
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _malay,
              decoration: const InputDecoration(labelText: 'Malay', border: OutlineInputBorder()),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _english,
              decoration: const InputDecoration(labelText: 'English', border: OutlineInputBorder()),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'How to sign it (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_mode == SignMode.word) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _topic,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Topic (optional)',
                  hintText: 'e.g. Time, People, Place',
                  helperText: 'Groups words in the Word lesson. Use the same spelling for the same topic.',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _sortOrder,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Position in list',
                helperText: 'Lower numbers come first',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Published'),
              subtitle: const Text('Visible to app users'),
              value: _published,
              onChanged: _busy ? null : (v) => setState(() => _published = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Camera can recognise it'),
              subtitle: const Text('Turn on only after retraining the model with this sign'),
              value: _recognizable,
              onChanged: _busy ? null : (v) => setState(() => _recognizable = v),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageBox extends StatelessWidget {
  const _ImageBox({required this.newImage, required this.current});

  final Uint8List? newImage;
  final Sign? current;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (newImage != null) {
      child = Image.memory(newImage!, fit: BoxFit.contain);
    } else if (current != null) {
      child = SignImage(current!, fit: BoxFit.contain);
    } else {
      child = const Center(child: Text('No picture yet'));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 200,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: child,
      ),
    );
  }
}
