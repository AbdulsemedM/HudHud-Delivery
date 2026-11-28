import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/features/checkout/data/models/branch_option.dart';
import 'package:hudhud_delivery/features/growth/data/models/checkout_quote_request.dart';

/// Food delivery review, phase 2: checkout shows which branch cooks the
/// order and lets the customer change it.
void main() {
  final options = [
    BranchOption.fromJson(const {
      'id': 2, 'name': 'North', 'distance_km': 0.1,
      'accepting_orders': false, 'state': 'closed', 'recommended': false,
    }),
    BranchOption.fromJson(const {
      'id': 1, 'name': 'Main', 'distance_km': 5.5,
      'accepting_orders': true, 'state': 'open', 'recommended': true,
    }),
    BranchOption.fromJson(const {
      'id': 3, 'name': 'East', 'distance_km': 7.0,
      'accepting_orders': true, 'state': 'open', 'recommended': false,
    }),
  ];

  test('without a choice the recommended (nearest open) branch is used', () {
    expect(BranchOption.pick(options)?.id, 1);
  });

  test("the customer's choice wins while that branch is open", () {
    expect(BranchOption.pick(options, chosenId: 3)?.id, 3);
    // A closed branch cannot be the choice.
    expect(BranchOption.pick(options, chosenId: 2)?.id, 1);
  });

  test('nothing to pick from an empty list', () {
    expect(BranchOption.pick(const []), isNull);
  });

  test('the quote sends the branch as the pickup branch', () {
    final body = const CheckoutQuoteRequest(
      vendorId: 9,
      branchId: 3,
      items: [],
      deliveryAddress: 'Bole',
      deliveryLatitude: 9.0,
      deliveryLongitude: 38.7,
    ).toJson();
    expect(body['pickup_branch_id'], 3);
  });
}
