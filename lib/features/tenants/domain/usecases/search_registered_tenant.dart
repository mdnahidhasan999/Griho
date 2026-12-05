import '../entities/repositories/tenant_repository.dart';
import '../entities/tenant_search_result.dart';

class SearchRegisteredTenant {
  final TenantRepository _repository;

  const SearchRegisteredTenant({required this._repository});

  // ============================================================
  // BY GRIHO ID
  // ============================================================

  Future<TenantSearchResult?> byPublicId(String publicId) {
    final normalizedPublicId = publicId.trim();

    if (normalizedPublicId.isEmpty) {
      return Future<TenantSearchResult?>.value(null);
    }

    return _repository.searchRegisteredTenantByPublicId(normalizedPublicId);
  }

  // ============================================================
  // BY PHONE
  // ============================================================

  Future<TenantSearchResult?> byPhone(String phone) {
    final normalizedPhone = phone.trim();

    if (normalizedPhone.isEmpty) {
      return Future<TenantSearchResult?>.value(null);
    }

    return _repository.searchRegisteredTenantByPhone(normalizedPhone);
  }
}
