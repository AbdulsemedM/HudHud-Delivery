import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/features/growth/data/models/checkout_quote.dart';
import 'package:hudhud_delivery/features/growth/data/models/checkout_quote_request.dart';

void main() {
  group('the quote request carries the payment method', () {
    CheckoutQuoteRequest request({String? method}) => CheckoutQuoteRequest(
          vendorId: 1,
          items: const [
            {'product_id': 1, 'quantity': 1}
          ],
          deliveryAddress: 'Bole',
          deliveryLatitude: 9.0,
          deliveryLongitude: 38.76,
          paymentMethod: method,
        );

    // THE POINT. Order creation always sends payment_method, and the server
    // adds the provider's 1% for Waafi and eDahab in the same function it
    // prices the quote with. A quote that omits the method is priced without
    // the 1% and the order is charged with it -- the customer sees one total
    // and pays another, which is the exact bug the backend's
    // quote-and-order-must-price-alike notes exist for.
    test('sends it, so the quote is priced the way the order will be', () {
      expect(request(method: 'waafi').toJson()['payment_method'], 'waafi');
    });

    test('omits it entirely when nothing is chosen yet', () {
      expect(request().toJson().containsKey('payment_method'), isFalse);
      expect(request(method: '  ').toJson().containsKey('payment_method'), isFalse);
    });

    /// The cache key exists so identical inputs are not re-quoted. If it
    /// ignored the method, picking Waafi would reuse the cash quote and the
    /// 1% would never appear.
    test('the cache key changes when the method changes', () {
      expect(
        request(method: 'waafi').cacheKey,
        isNot(equals(request(method: 'cash_on_delivery').cacheKey)),
      );
    });
  });

  group('the charge is parsed for display', () {
    Map<String, dynamic> body(Map<String, dynamic>? charge) => {
          'subtotal': 420.0,
          'items_discount': 0,
          'delivery_fee': 40.0,
          'total': 464.6,
          'currency': 'ETB',
          if (charge != null) 'payment_service_charge': charge,
        };

    test('label, percent and amount come through', () {
      final quote = CheckoutQuote.fromJson(body({
        'label': 'Payment service charge',
        'percent': 1,
        'amount': 4.6,
      }));

      expect(quote.paymentServiceCharge, isNotNull);
      expect(quote.paymentServiceCharge!.label, 'Payment service charge');
      expect(quote.paymentServiceCharge!.percent, 1.0);
      expect(quote.paymentServiceCharge!.amount, 4.6);
      expect(quote.paymentServiceCharge!.isCharged, isTrue);
    });

    // The server sends null rather than a zero block, so no line is drawn.
    // A "Payment service charge 0.00" invites the question of what it is for.
    test('absent means no charge and no line', () {
      expect(CheckoutQuote.fromJson(body(null)).paymentServiceCharge, isNull);
    });

    /// An older backend that has never heard of this field must not break
    /// checkout -- the app ships ahead of the server more often than not.
    test('an older backend without the field still parses', () {
      final quote = CheckoutQuote.fromJson(body(null));
      expect(quote.total, 464.6);
      expect(quote.paymentServiceCharge, isNull);
    });

    /// The label is the server's, so the name the customer reads is the one
    /// the books use. But a malformed block must not render a blank line.
    test('a missing label falls back rather than showing nothing', () {
      final quote = CheckoutQuote.fromJson(body({'percent': 1, 'amount': 4.6}));
      expect(quote.paymentServiceCharge!.label, 'Payment service charge');
    });
  });
}
