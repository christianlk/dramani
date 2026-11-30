class AppConfig {
  static const appName = 'DRAMANI';
  static const supabaseUrl = 'https://dqtnvceuqnzfplscbibi.supabase.co';
  static const supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRxdG52Y2V1cW56ZnBsc2NiaWJpIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYwMTY3ODEsImV4cCI6MjExMTU5Mjc4MX0.-gDxaPSsroedeVbNKoJxeNUuf4ENRw9vLeCs7H-WVFQ';
  static const authRedirect = 'com.dramani.app://login-callback';
  static String inviteLink(String code) => '$supabaseUrl/functions/v1/invite?c=$code';

  /// Email-code sign-up is only accepted for these providers (also enforced by the server).
  static const allowedDomains = {
    'gmail.com', 'googlemail.com',
    'yahoo.com', 'yahoo.fr', 'yahoo.co.uk', 'ymail.com', 'rocketmail.com',
    'outlook.com', 'outlook.fr', 'hotmail.com', 'hotmail.fr', 'live.com', 'live.fr', 'msn.com',
    'icloud.com', 'me.com', 'mac.com',
  };

  static bool emailAllowed(String email) {
    final parts = email.trim().toLowerCase().split('@');
    return parts.length == 2 && parts[0].isNotEmpty && allowedDomains.contains(parts[1]);
  }
}
