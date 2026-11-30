class SupabaseEnv {
  const SupabaseEnv({required this.url, required this.anonKey});

  final String url;
  final String anonKey;

  static String normalizeUrl(String raw) {
    var url = raw.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    const restPath = '/rest/v1';
    if (url.endsWith(restPath)) {
      url = url.substring(0, url.length - restPath.length);
    }
    return url;
  }

  static SupabaseEnv? fromMap(Map<String, String> values) {
    final url = values['SUPABASE_URL']?.trim() ?? '';
    final anonKey = values['SUPABASE_ANON_KEY']?.trim() ?? '';
    if (url.isEmpty || anonKey.isEmpty) return null;
    return SupabaseEnv(url: normalizeUrl(url), anonKey: anonKey);
  }
}
