import 'package:flutter/foundation.dart';

/// Pengendali state pencarian dan filter Katalog yang dapat diperbarui dari
/// Beranda maupun langsung dari tab Katalog.
class CatalogFilterController extends ChangeNotifier {
  String _query = '';
  String? _district;
  String? _category;

  String get query => _query;
  String? get district => _district;
  String? get category => _category;

  bool get hasActiveFilters =>
      _query.trim().isNotEmpty || _district != null || _category != null;

  void setQuery(String value) {
    if (_query == value) {
      return;
    }
    _query = value;
    notifyListeners();
  }

  void setDistrict(String? value) {
    if (_district == value) {
      return;
    }
    _district = value;
    notifyListeners();
  }

  void setCategory(String? value) {
    if (_category == value) {
      return;
    }
    _category = value;
    notifyListeners();
  }

  /// Menerapkan pencarian atau filter awal dari halaman Beranda secara bersih.
  void applyPreset({
    String query = '',
    String? district,
    String? category,
  }) {
    final trimmed = query.trim();
    if (_query == trimmed && _district == district && _category == category) {
      return;
    }
    _query = trimmed;
    _district = district;
    _category = category;
    notifyListeners();
  }

  void reset() {
    if (!hasActiveFilters && _query.isEmpty) {
      return;
    }
    _query = '';
    _district = null;
    _category = null;
    notifyListeners();
  }
}
