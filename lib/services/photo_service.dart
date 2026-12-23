import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Fotoğraf seçme ve Supabase Storage'a yükleme.
///
/// Kova özeldir: yol {familyId}/{babyId}/{dosya}; yalnız aile üyeleri erişir
/// (storage.objects RLS). Satırlarda URL değil yol saklanır; gösterirken
/// [signedUrl] ile süreli bağlantı alınır.
class PhotoService {
  static final PhotoService instance = PhotoService._();
  PhotoService._();

  final ImagePicker _picker = ImagePicker();
  StorageFileApi get _bucket =>
      Supabase.instance.client.storage.from(SupabaseConfig.photoBucket);

  Future<File?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? quality,
  }) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        imageQuality: quality,
      );
      return picked == null ? null : File(picked.path);
    } catch (e) {
      debugPrint('Fotoğraf seçilemedi: $e');
      return null;
    }
  }

  /// Bebek profil fotoğrafı; dönen değer Storage yoludur (hata: null).
  Future<String?> uploadBabyPhoto(
      String familyId, String babyId, File photo) async {
    final path = '$familyId/$babyId/profile.jpg';
    try {
      await _bucket.upload(path, photo,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
      return path;
    } catch (e) {
      debugPrint('Fotoğraf yüklenemedi: $e');
      return null;
    }
  }

  /// Gösterim için süreli bağlantı (varsayılan 1 saat).
  Future<String?> signedUrl(String path, {int seconds = 3600}) async {
    try {
      return await _bucket.createSignedUrl(path, seconds);
    } catch (e) {
      debugPrint('Fotoğraf bağlantısı alınamadı: $e');
      return null;
    }
  }

  Future<bool> deletePhoto(String path) async {
    try {
      await _bucket.remove([path]);
      return true;
    } catch (e) {
      debugPrint('Fotoğraf silinemedi: $e');
      return false;
    }
  }

  /// Ailenin tüm fotoğrafları ({familyId}/{babyId}/...). Hata fırlatır:
  /// hesap silme, dosyalar silinmeden devam etmemeli.
  Future<void> deleteFamilyPhotos(String familyId) async {
    for (final dir in await _bucket.list(path: familyId)) {
      final folder = '$familyId/${dir.name}';
      final files = await _bucket.list(path: folder);
      if (files.isEmpty) continue;
      await _bucket.remove([for (final f in files) '$folder/${f.name}']);
    }
  }
}
