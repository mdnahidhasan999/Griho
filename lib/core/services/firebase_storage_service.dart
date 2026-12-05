// noinspection SpellCheckingInspection
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

import '../utils/image_compression_helper.dart';

class FirebaseStorageService {
  static const int _maxUploadSizeBytes = 5 * 1024 * 1024; // 5 MB safety limit

  final FirebaseStorage _storage;

  FirebaseStorageService({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  /// 1. Upload User Profile Avatar (or Profile Document such as NID)
  /// Matches storage.rules: /users/{userId}/profile/{fileName}
  Future<String> uploadUserProfilePhoto({
    required String userId,
    required File imageFile,
    String prefix = 'avatar',
  }) async {
    final normalizedUid = userId.trim();
    if (normalizedUid.isEmpty) {
      throw ArgumentError('User ID cannot be empty.');
    }

    final safePrefix = _sanitizeFileToken(prefix, fallback: 'avatar');
    final fileName =
        '${safePrefix}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final path = 'users/$normalizedUid/profile/$fileName';
    final preset = safePrefix.toLowerCase().contains('nid')
        ? GrihoImagePreset.document
        : GrihoImagePreset.avatar;

    return _compressAndUpload(
      storagePath: path,
      rawFile: imageFile,
      preset: preset,
    );
  }

  /// 2. Upload Tenant Photo or NID Image
  /// Matches storage.rules: /properties/{propertyId}/tenants/{tenantId}/{fileName}
  Future<String> uploadTenantDocument({
    required String propertyId,
    required String tenantId,
    required String docType, // e.g., 'photo', 'nid_front', 'nid_back'
    required File imageFile,
  }) async {
    final normalizedPropId = propertyId.trim();
    final normalizedTenantId = tenantId.trim();
    if (normalizedPropId.isEmpty || normalizedTenantId.isEmpty) {
      throw ArgumentError('Property ID and Tenant ID are required.');
    }

    final safeType = _sanitizeFileToken(docType, fallback: 'doc');
    final fileName = '${safeType}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final path =
        'properties/$normalizedPropId/tenants/$normalizedTenantId/$fileName';
    final preset = safeType.toLowerCase() == 'photo'
        ? GrihoImagePreset.avatar
        : GrihoImagePreset.document;

    return _compressAndUpload(
      storagePath: path,
      rawFile: imageFile,
      preset: preset,
    );
  }

  /// 3. Upload Payment Proof / Screenshot
  /// Matches storage.rules: /properties/{propertyId}/payments/{paymentId}/{fileName}
  Future<String> uploadPaymentProof({
    required String propertyId,
    required String paymentId,
    required File imageFile,
  }) async {
    final normalizedPropId = propertyId.trim();
    final normalizedPaymentId = paymentId.trim();
    if (normalizedPropId.isEmpty || normalizedPaymentId.isEmpty) {
      throw ArgumentError('Property ID and Payment ID are required.');
    }

    final fileName = 'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final path =
        'properties/$normalizedPropId/payments/$normalizedPaymentId/$fileName';

    return _compressAndUpload(
      storagePath: path,
      rawFile: imageFile,
      preset: GrihoImagePreset.document,
    );
  }

  /// Safely delete an old Firebase Storage image using its download URL
  Future<void> deleteFileByUrl(String? url) async {
    final normalizedUrl = url?.trim() ?? '';
    if (normalizedUrl.isEmpty) return;

    final isFirebaseStorageUrl =
        normalizedUrl.startsWith('gs://') ||
        normalizedUrl.contains('firebasestorage.googleapis.com') ||
        normalizedUrl.contains('firebasestorage.app');
    if (!isFirebaseStorageUrl) return;

    try {
      await _storage.refFromURL(normalizedUrl).delete();
    } catch (_) {
      // Ignore if file already deleted or access is restricted
    }
  }

  String _sanitizeFileToken(String raw, {required String fallback}) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  String _resolveContentType(File file, {required bool isCompressed}) {
    if (isCompressed) return 'image/jpeg';
    final lower = file.path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<String> _compressAndUpload({
    required String storagePath,
    required File rawFile,
    GrihoImagePreset preset = GrihoImagePreset.document,
  }) async {
    if (!await rawFile.exists()) {
      throw StateError('Selected image file could not be found.');
    }

    File? compressed;
    try {
      compressed = await ImageCompressionHelper.compressWithPreset(
        rawFile,
        preset: preset,
      );
      final fileToUpload = compressed ?? rawFile;

      final int sizeBytes = await fileToUpload.length();
      if (sizeBytes <= 0) {
        throw StateError('Selected image file is empty.');
      }
      if (sizeBytes > _maxUploadSizeBytes) {
        throw StateError(
          'Image exceeds the 5 MB limit even after compression.',
        );
      }

      final ref = _storage.ref().child(storagePath);
      final metadata = SettableMetadata(
        contentType: _resolveContentType(
          fileToUpload,
          isCompressed: compressed != null,
        ),
      );
      final taskSnapshot = await ref.putFile(fileToUpload, metadata);
      return await taskSnapshot.ref.getDownloadURL();
    } finally {
      // Always clean up temporary compressed file even if validation or upload fails
      if (compressed != null &&
          compressed.path != rawFile.path &&
          await compressed.exists()) {
        try {
          await compressed.delete();
        } catch (_) {}
      }
    }
  }
}
