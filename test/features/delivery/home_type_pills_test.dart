import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/core/api/api_service.dart';
import 'package:hudhud_delivery/features/categories/bloc/categories_bloc.dart';
import 'package:hudhud_delivery/features/categories/data/data_provider/categories_data_provider.dart';
import 'package:hudhud_delivery/features/categories/data/repository/categories_repository.dart';
import 'package:hudhud_delivery/features/products/data/products_data_provider.dart';
import 'package:hudhud_delivery/features/products/data/products_repository.dart';
import 'package:hudhud_delivery/features/vendors/data/data_provider/vendors_data_provider.dart';
import 'package:hudhud_delivery/features/vendors/data/repository/vendors_repository.dart';

/// The vendor-type pills on Home narrow categories, stores and Most Popular
/// together. These cover the two places that can silently undo that: a pill
/// that never reaches the request, and a slow reply for the previous pill
/// landing after the current one.

class _RecordingVendorsProvider extends VendorsDataProvider {
  _RecordingVendorsProvider() : super(apiService: ApiService.instance);

  final calls = <bool>[];

  @override
  Future<Map<String, dynamic>> getVendorSectors({bool withProducts = false}) async {
    calls.add(withProducts);
    return {'statusCode': 200, 'data': {'success': true, 'data': []}, 'errorMessage': null};
  }
}

/// Answers each getCategories call only when the test completes it.
class _ControlledCategories extends CategoriesRepository {
  _ControlledCategories()
      : super(
          categoriesDataProvider:
              CategoriesDataProvider(apiService: ApiService.instance),
        );

  final requests = <({String? sector, Completer<CategoriesListResult> reply})>[];

  @override
  Future<CategoriesListResult> getCategories({int page = 1, String? sector}) {
    final reply = Completer<CategoriesListResult>();
    requests.add((sector: sector, reply: reply));
    return reply.future;
  }
}

CategoriesListResult _result(int lastPage) =>
    CategoriesListResult(items: const [], currentPage: 1, lastPage: lastPage);

void main() {
  test('the pills ask only for types whose shops sell something', () async {
    final provider = _RecordingVendorsProvider();
    await VendorsRepository(vendorsDataProvider: provider)
        .getSectorOptions(withProducts: true);

    expect(provider.calls, [true]);
  });

  group('categories follow the pill', () {
    late _ControlledCategories categories;
    late CategoriesBloc bloc;

    setUp(() {
      categories = _ControlledCategories();
      bloc = CategoriesBloc(
        categories,
        ProductsRepository(
          productsDataProvider:
              ProductsDataProvider(apiService: ApiService.instance),
        ),
      );
    });

    tearDown(() => bloc.close());

    test('the chosen type is sent with the request', () async {
      bloc.add(FetchCategoriesListEvent(sector: 'pharmacy'));
      await pumpEventQueue();

      expect(categories.requests.single.sector, 'pharmacy');
    });

    test('a slow reply for the previous pill cannot replace the current one', () async {
      final seen = <CategoriesState>[];
      final sub = bloc.stream.listen(seen.add);

      bloc.add(FetchCategoriesListEvent()); // All
      bloc.add(FetchCategoriesListEvent(sector: 'pharmacy'));
      await pumpEventQueue();
      expect(categories.requests.map((r) => r.sector), [null, 'pharmacy']);

      // Pharmacy answers first; the older "All" answer arrives afterwards.
      categories.requests[1].reply.complete(_result(2));
      await pumpEventQueue();
      categories.requests[0].reply.complete(_result(9));
      await pumpEventQueue();
      await sub.cancel();

      final landed = seen.whereType<FetchCategoriesListSuccess>().toList();
      expect(landed, hasLength(1));
      expect(landed.single.result.lastPage, 2, reason: 'only the Pharmacy list may land');
    });
  });
}
