import 'package:hudhud_delivery/core/api/api_constants.dart';
import 'package:hudhud_delivery/core/api/api_service.dart';
import 'package:hudhud_delivery/features/products/model/products_query.dart';

class ProductsDataProvider {
  final ApiService apiService;

  ProductsDataProvider({required this.apiService});

  /// GET /api/products with query params from [query].
  Future<Map<String, dynamic>> getProducts(ProductsQuery query) async {
    try {
      final response = await apiService.get(
        '${ApiConstants.baseUrl}${ApiConstants.products}',
        queryParameters: query.toQueryParameters(),
      );
      return {
        'statusCode': response.statusCode,
        'data': response.data,
        'errorMessage': null,
      };
    } on ApiException catch (e) {
      return {
        'statusCode': e.statusCode,
        'data': null,
        'errorMessage': e.message,
      };
    } on Exception catch (e) {
      return {'statusCode': 500, 'data': null, 'errorMessage': e.toString()};
    }
  }

  /// GET /api/popular/products
  Future<Map<String, dynamic>> getPopularProducts({
    String? period,
    int? vendorId,
    int? categoryId,
    String? sector,
    bool excludeOutOfStock = true,
    double? latitude,
    double? longitude,
  }) async {
    try {
      // API expects 1/0 — boolean "true"/"false" triggers HTTP 500 on this route.
      final queryParameters = <String, dynamic>{
        if (period != null && period.isNotEmpty) 'period': period,
        if (vendorId != null) 'vendor_id': vendorId,
        if (categoryId != null) 'category_id': categoryId,
        // Vendor type key: only that type's shops' products.
        if (sector != null && sector.isNotEmpty) 'sector': sector,
        'exclude_out_of_stock': excludeOutOfStock ? 1 : 0,
        // Where the customer is: the API returns each shop's delivery fee
        // calculated from here (vendor_shop.delivery_fee).
        if (latitude != null && longitude != null) ...{
          'latitude': latitude,
          'longitude': longitude,
        },
      };

      final response = await apiService.get(
        '${ApiConstants.baseUrl}${ApiConstants.popularProducts}',
        queryParameters: queryParameters,
      );
      return {
        'statusCode': response.statusCode,
        'data': response.data,
        'errorMessage': null,
      };
    } on ApiException catch (e) {
      return {
        'statusCode': e.statusCode,
        'data': null,
        'errorMessage': e.message,
      };
    } on Exception catch (e) {
      return {'statusCode': 500, 'data': null, 'errorMessage': e.toString()};
    }
  }
}
