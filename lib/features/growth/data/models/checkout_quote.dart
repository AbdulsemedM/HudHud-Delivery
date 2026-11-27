import 'growth_json.dart';
import 'plus.dart';

/// Server-side price breakdown from `POST /api/customer/checkout/quote`.
///
/// Display only — order creation recomputes every number server-side.
class CheckoutQuote {
  final double subtotal;
  final double deliveryFee;
  final double deliveryFeeBeforeDiscounts;
  final CheckoutQuoteFreeDelivery freeDelivery;
  final CheckoutQuoteCoupon? coupon;
  final CheckoutQuotePoints points;
  final double total;
  final String currency;

  /// Phase 3: `{"member":bool,"applied":bool}`; null when absent.
  final CheckoutQuotePlus? plus;

  /// Phase 4 HudHud Set block (`set`); null when absent (older backend).
  final CheckoutQuoteSet? hudhudSet;

  /// The payment provider's own cut, added on top (Waafi, eDahab).
  /// Null when the chosen method adds nothing, which is every other method.
  final CheckoutQuoteServiceCharge? paymentServiceCharge;

  const CheckoutQuote({
    required this.subtotal,
    required this.deliveryFee,
    required this.deliveryFeeBeforeDiscounts,
    required this.freeDelivery,
    required this.coupon,
    required this.points,
    required this.total,
    required this.currency,
    this.plus,
    this.hudhudSet,
    this.paymentServiceCharge,
  });

  /// HudHud Plus made the delivery free on this quote.
  bool get plusApplied => plus != null && plus!.applied;

  /// HudHud funds (part of) the delivery fee because the cart is sets only.
  bool get setDeliveryIncluded => hudhudSet != null && hudhudSet!.applied;

  /// Delivery fee was reduced (free delivery, coupon or points).
  bool get deliveryFeeDiscounted =>
      deliveryFeeBeforeDiscounts > deliveryFee + 0.009;

  /// Delivery fee is zero only because of a discount.
  bool get isDeliveryFree =>
      deliveryFee <= 0.009 && deliveryFeeBeforeDiscounts > 0.009;

  double get couponDiscount =>
      coupon != null && coupon!.valid ? coupon!.discountAmount : 0;

  double get pointsDiscount => points.discountAmount;

  factory CheckoutQuote.fromJson(Map<String, dynamic> json) {
    final fee = growthDouble(json['delivery_fee']);
    final couponJson = growthMap(json['coupon']);
    return CheckoutQuote(
      // Backend also returns `items_discount` (per-product sale prices) and
      // computes total = subtotal - items_discount - coupon + delivery_fee.
      // Show the net subtotal so the displayed lines add up to the total.
      subtotal: growthDouble(json['subtotal']) -
          growthDouble(json['items_discount']),
      deliveryFee: fee,
      deliveryFeeBeforeDiscounts:
          growthDouble(json['delivery_fee_before_discounts'], fee),
      freeDelivery: CheckoutQuoteFreeDelivery.fromJson(
        growthMap(json['free_delivery']) ?? const {},
      ),
      coupon:
          couponJson == null ? null : CheckoutQuoteCoupon.fromJson(couponJson),
      points: CheckoutQuotePoints.fromJson(
        growthMap(json['points']) ?? const {},
      ),
      total: growthDouble(json['total']),
      currency: growthString(json['currency']) ?? 'ETB',
      plus: growthMap(json['plus']) == null
          ? null
          : CheckoutQuotePlus.fromJson(growthMap(json['plus'])!),
      hudhudSet: growthMap(json['set']) == null
          ? null
          : CheckoutQuoteSet.fromJson(growthMap(json['set'])!),
      paymentServiceCharge: growthMap(json['payment_service_charge']) == null
          ? null
          : CheckoutQuoteServiceCharge.fromJson(
              growthMap(json['payment_service_charge'])!,
            ),
    );
  }

  /// Parses a full `{success, data}` body; `null` when not a valid quote.
  static CheckoutQuote? tryParseResponseBody(dynamic body) {
    final data = growthEnvelopeData(body);
    if (data == null) return null;
    if (!data.containsKey('total') || !data.containsKey('subtotal')) {
      return null;
    }
    try {
      return CheckoutQuote.fromJson(data);
    } catch (_) {
      return null;
    }
  }
}

/// `quote.payment_service_charge`: `{label, percent, amount}`.
///
/// The label comes from the server rather than the app, so the name the
/// customer reads is the same one the books use.
class CheckoutQuoteServiceCharge {
  final String label;
  final double percent;
  final double amount;

  const CheckoutQuoteServiceCharge({
    required this.label,
    required this.percent,
    required this.amount,
  });

  bool get isCharged => amount > 0.009;

  factory CheckoutQuoteServiceCharge.fromJson(Map<String, dynamic> json) {
    return CheckoutQuoteServiceCharge(
      label: growthString(json['label']) ?? 'Payment service charge',
      percent: growthDouble(json['percent']),
      amount: growthDouble(json['amount']),
    );
  }
}

/// `quote.set` from CheckoutPricingService / HudHudSetService::checkoutStep:
/// `{enabled, eligible, applied, subsidy, cap, max_per_order, reason}`.
class CheckoutQuoteSet {
  final bool enabled;
  final bool eligible;
  final bool applied;
  final double subsidy;
  final double cap;
  final int maxPerOrder;

  /// `mixed_cart`, `over_max_quantity`, `not_approved`, `unavailable`,
  /// `has_item_discount`, `vendor_closed`, `over_max_price`,
  /// `currency_unavailable` or null.
  final String? reason;

  const CheckoutQuoteSet({
    required this.enabled,
    required this.eligible,
    required this.applied,
    required this.subsidy,
    required this.cap,
    required this.maxPerOrder,
    this.reason,
  });

  bool get isOverMaxQuantity => reason == 'over_max_quantity';
  bool get isMixedCart => reason == 'mixed_cart';

  factory CheckoutQuoteSet.fromJson(Map<String, dynamic> json) {
    final max = growthInt(json['max_per_order'], 1);
    return CheckoutQuoteSet(
      enabled: growthBool(json['enabled']),
      eligible: growthBool(json['eligible']),
      applied: growthBool(json['applied']),
      subsidy: growthDouble(json['subsidy']),
      cap: growthDouble(json['cap']),
      maxPerOrder: max > 0 ? max : 1,
      reason: growthString(json['reason']),
    );
  }
}

class CheckoutQuoteFreeDelivery {
  final bool enabled;
  final double threshold;
  final bool applied;
  final double remaining;

  const CheckoutQuoteFreeDelivery({
    required this.enabled,
    required this.threshold,
    required this.applied,
    required this.remaining,
  });

  /// Show the "add X more" hint.
  bool get showHint => enabled && !applied && remaining > 0.009;

  /// 0..1 progress toward the threshold.
  double get progress {
    if (threshold <= 0) return applied ? 1 : 0;
    final done = (threshold - remaining) / threshold;
    if (done.isNaN) return 0;
    return done.clamp(0.0, 1.0).toDouble();
  }

  factory CheckoutQuoteFreeDelivery.fromJson(Map<String, dynamic> json) {
    return CheckoutQuoteFreeDelivery(
      enabled: growthBool(json['enabled']),
      threshold: growthDouble(json['threshold']),
      applied: growthBool(json['applied']),
      remaining: growthDouble(json['remaining']),
    );
  }
}

class CheckoutQuoteCoupon {
  final String code;
  final bool valid;
  final double discountAmount;
  final bool freeDelivery;
  final String? message;

  const CheckoutQuoteCoupon({
    required this.code,
    required this.valid,
    required this.discountAmount,
    required this.freeDelivery,
    this.message,
  });

  factory CheckoutQuoteCoupon.fromJson(Map<String, dynamic> json) {
    return CheckoutQuoteCoupon(
      code: growthString(json['code']) ?? '',
      valid: growthBool(json['valid']),
      discountAmount: growthDouble(json['discount_amount']),
      freeDelivery: growthBool(json['free_delivery']),
      message: growthString(json['message']),
    );
  }
}

class CheckoutQuotePoints {
  final int balance;
  final int requested;
  final int redeemed;
  final double discountAmount;
  final int maxRedeemable;

  const CheckoutQuotePoints({
    required this.balance,
    required this.requested,
    required this.redeemed,
    required this.discountAmount,
    required this.maxRedeemable,
  });

  factory CheckoutQuotePoints.fromJson(Map<String, dynamic> json) {
    return CheckoutQuotePoints(
      balance: growthInt(json['balance']),
      requested: growthInt(json['requested']),
      redeemed: growthInt(json['redeemed']),
      discountAmount: growthDouble(json['discount_amount']),
      maxRedeemable: growthInt(json['max_redeemable']),
    );
  }
}

/// ETB value of [points] at the configured redeem rate
/// (`redeemValue` ETB per `redeemPoints` points).
double pointsToEtb(int points, {required int redeemPoints, required double redeemValue}) {
  if (points <= 0 || redeemPoints <= 0 || redeemValue <= 0) return 0;
  return (points ~/ redeemPoints) * redeemValue;
}
