/// Supabase connection. The publishable key is safe to ship inside the app:
/// every table is protected by Row Level Security (see supabase/migrations).
/// Override per build with --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ntsofsyskrftlmqruyrh.supabase.co',
  );
  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'sb_publishable_NvNUob26LPwTxX6yRzg4wg_DAb4F7t8',
  );
  static const mediaBucket = 'review-media';
  static const supportEmail = 'salihalshmarry1@gmail.com';
}
