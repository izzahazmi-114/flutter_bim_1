import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shows the report of the previous crash (captured natively by
/// CrashReporter.kt) so it can be copied without `adb logcat`.
class CrashReport {
  static const _channel = MethodChannel('bim/crash');

  /// Returns true if a report was shown.
  static Future<bool> showIfAny(BuildContext context) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    String? report;
    try {
      report = await _channel.invokeMethod<String>('takeLastCrash');
    } catch (_) {
      return false;
    }
    if (report == null || !context.mounted) return false;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('The app crashed last time'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(report!, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          FilledButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copy'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: report!));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Crash report copied')));
            },
          ),
        ],
      ),
    );
    return true;
  }
}
