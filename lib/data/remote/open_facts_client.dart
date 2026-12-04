import 'package:dio/dio.dart';

import '../../domain/models/product_type.dart';

class LookupResult {
  const LookupResult({required this.name, this.imageUrl, required this.type});
  final String name;
  final String? imageUrl;
  final ProductType type;
}

/// Open Food Facts (żywność) oraz siostrzane bazy Open Beauty Facts
/// i Open Products Facts (kosmetyki, chemia, inne) — to samo API.
class OpenFactsClient {
  OpenFactsClient(this._dio);
  final Dio _dio;

  static const _sources = <(String, ProductType)>[
    ('https://world.openfoodfacts.org', ProductType.food),
    ('https://world.openbeautyfacts.org', ProductType.household),
    ('https://world.openproductsfacts.org', ProductType.household),
  ];

  Future<LookupResult?> lookup(String code) async {
    for (final (base, type) in _sources) {
      try {
        final res = await _dio.get<Map<String, dynamic>>(
          '$base/api/v2/product/$code.json',
          queryParameters: {
            'fields':
                'product_name,product_name_pl,brands,image_front_small_url,image_front_url',
          },
        );
        final data = res.data;
        if (data == null || data['status'] != 1) continue;
        final prod = data['product'];
        if (prod is! Map<String, dynamic>) continue;

        final name = _firstNonEmpty([prod['product_name_pl'], prod['product_name']]);
        if (name == null) continue;

        final brandRaw = prod['brands'];
        final brand = brandRaw is String && brandRaw.trim().isNotEmpty
            ? brandRaw.split(',').first.trim()
            : null;
        final fullName =
            (brand != null && !name.toLowerCase().contains(brand.toLowerCase()))
                ? '$name ($brand)'
                : name;

        return LookupResult(
          name: fullName,
          imageUrl: _firstNonEmpty(
              [prod['image_front_small_url'], prod['image_front_url']]),
          type: type,
        );
      } on DioException catch (e) {
        // Brak sieci → nie ma sensu pytać kolejnych baz.
        if (e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.connectionTimeout) {
          return null;
        }
        continue;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  static String? _firstNonEmpty(List<dynamic> values) {
    for (final v in values) {
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }
}
