import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/features/orders/data/models/order_model.dart';

Map<String, dynamic> _order(Map<String, dynamic> extra) => {
      'id': 41,
      'order_number': 'ORD-41',
      'user_id': 7,
      'vendor_id': 3,
      'subtotal': '300.00',
      'delivery_fee': '50.00',
      'tax_amount': '0.00',
      'discount_amount': '0.00',
      'total_amount': '350.00',
      'payment_method': 'cash_on_delivery',
      'status': 'pending',
      'delivery_address': 'Bole',
      'created_at': '2026-11-28T10:00:00Z',
      'updated_at': '2026-11-28T10:00:00Z',
      ...extra,
    };

/// Food delivery review: after pickup the timeline fell back to "Order
/// placed" because the API says `in_transit`, which the app did not know.
void main() {
  test('in_transit is out for delivery, with every earlier step done', () {
    final order = OrderModel.fromJson(_order({
      'status': 'in_transit',
      'ready_at': '2026-11-28T10:20:00Z',
      'picked_up_at': '2026-11-28T10:25:00Z',
    }));

    expect(order.isOutForDelivery, isTrue);
    expect(order.isConfirmed, isTrue);
    expect(order.statusDisplayName, 'Out for Delivery');
  });

  test('a ready order a rider accepted still reads as ready', () {
    final order = OrderModel.fromJson(_order({
      'status': 'accepted',
      'ready_at': '2026-11-28T10:20:00Z',
    }));

    expect(order.isReadyForPickup, isTrue);
    expect(order.isConfirmed, isTrue);
    expect(order.isOutForDelivery, isFalse);
    expect(order.statusDisplayName, 'Ready for Pickup');
  });

  test('paid and accepted get readable names', () {
    expect(OrderModel.fromJson(_order({'status': 'paid'})).statusDisplayName, 'Paid');
    expect(OrderModel.fromJson(_order({'status': 'accepted'})).statusDisplayName, 'Confirmed');
  });
}
