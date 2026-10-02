/// Supabase project used for dictionary content (see supabase/schema.sql).
///
/// The anon key is public by design; row level security protects the data.
/// Override for another project with
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`.
class SupabaseConfig {
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://slbfifojvitjyfbmzmkm.supabase.co',
  );
  static const anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNsYmZpZm9qdml0anlmYm16bWttIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTA2NDkxMTQsImV4cCI6MjEwNjIyNTExNH0.OGnV8E7ePvzYfH-Z4LF7Qm7g3_9gj1WI2jDZUM1RRqU',
  );

  /// Public URL of a file in the 'sign-images' storage bucket. Each path
  /// segment is percent-encoded, since older uploads have spaces in their
  /// names (e.g. "word/saya sayang awak_123.jpg").
  static String signImageUrl(String path) =>
      '$url/storage/v1/object/public/sign-images/${path.split('/').map(Uri.encodeComponent).join('/')}';
}
