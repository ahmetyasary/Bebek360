/// Supabase projesi (Smartlogy organizasyonu, West EU / Paris).
///
/// Publishable key istemciye gömülmek için tasarlanmıştır; erişimi RLS
/// politikaları sınırlar (supabase/migrations). Secret / service_role anahtarı
/// hiçbir zaman uygulamaya konmaz.
class SupabaseConfig {
  static const url = 'https://gjgrtycuuaslhcmlsjsu.supabase.co';
  static const publishableKey = 'sb_publishable_i7pNpB92GnworWXd4n6fSg_utzpmQBg';

  /// Fotoğraflar: photos/{familyId}/{babyId}/{dosya}
  static const photoBucket = 'photos';
}
