/// Codes this screen will DISPLAY if the server offers them (no wallet — you
/// cannot top a wallet up from itself — and no COD).
///
/// This is an allow-list, not an offer. A code being here means "render it if
/// the API sends it", never "show it regardless". eBirr Coop and Kaafi are
/// listed so that the day their credentials land on the server and
/// `payments:sync-methods` activates them, they appear with no app release.
const Set<String> kWalletFundingMethodCodes = {
  'qpay',
  'waafi',
  'edahab',
  'sahay',
  'ebirr',
  'ebirr_kaafi',
  'ebirr_coop',
};

/// Display order for wallet top-up (QPay first, then eBirr Coop / Kaafi).
const List<String> kWalletFundingMethodOrder = [
  'qpay',
  'ebirr_coop',
  'ebirr_kaafi',
  'waafi',
  'edahab',
  'sahay',
  'ebirr',
];

/// What to show when the registry cannot be reached at all.
///
/// THIS LIST USED TO CONTAIN SIX METHODS: qpay, ebirr_coop, ebirr_kaafi,
/// waafi, edahab and sahay, every one of them `enabled: true`. Five of those
/// six cannot take a single birr. The server refuses them three times over —
/// `payments.retired` in version control, PAYMENT_GATEWAYS_ENABLED on the box,
/// and the credential guard in App\Support\PaymentGatewayCredentials — and the
/// app handed them to the customer anyway the moment one API call failed.
///
/// That is not a hypothetical. Hargeisa advertised Waafi and eDahab for weeks
/// with neither active, and nobody reported it, because a customer who taps a
/// dead option does not file a bug: they put the phone down. A fallback that
/// invents a payment rail is worse than no fallback, because the failure
/// arrives after the customer has committed.
///
/// So the fallback is now the one rail that is actually credentialed. Every
/// other method must come from the server, which is the only thing that knows
/// whether it can settle.
const List<Map<String, dynamic>> kDefaultWalletFundingMethods = [
  {'id': 'qpay', 'name': 'All Banks', 'enabled': true, 'can_use': true},
];

List<Map<String, dynamic>> filterWalletFundingMethods(
  List<Map<String, dynamic>> methods,
) {
  final filtered = methods.where((m) {
    final id = m['id']?.toString();
    return id != null && kWalletFundingMethodCodes.contains(id);
  }).toList();
  return filtered.isNotEmpty
      ? filtered
      : List<Map<String, dynamic>>.from(kDefaultWalletFundingMethods);
}

/// QPay is hidden only when the backend explicitly marks it unavailable.
bool isQPayMethodAvailable(Map<String, dynamic> method) {
  final id = method['id']?.toString();
  if (id != 'qpay') return true;

  final availability = method['availability_code']?.toString();
  if (availability == 'QPAY_NOT_CONFIGURED') return false;

  if (method['can_use'] == false || method['enabled'] == false) return false;

  return true;
}

int _walletFundingMethodRank(String? id) {
  if (id == null || id.isEmpty) return kWalletFundingMethodOrder.length;
  final index = kWalletFundingMethodOrder.indexOf(id);
  return index == -1 ? kWalletFundingMethodOrder.length : index;
}

List<Map<String, dynamic>> sortWalletFundingMethods(
  List<Map<String, dynamic>> methods,
) {
  final sorted = List<Map<String, dynamic>>.from(methods);
  sorted.sort(
    (a, b) => _walletFundingMethodRank(a['id']?.toString())
        .compareTo(_walletFundingMethodRank(b['id']?.toString())),
  );
  return sorted;
}

/// Ensures QPay appears in the list when the API omits it (legacy endpoints).
List<Map<String, dynamic>> ensureQPayInWalletMethods(
  List<Map<String, dynamic>> methods,
) {
  if (methods.any((m) => m['id']?.toString() == 'qpay')) {
    return methods;
  }
  return [
    Map<String, dynamic>.from(kDefaultWalletFundingMethods.first),
    ...methods,
  ];
}

List<Map<String, dynamic>> applyQPayAvailabilityRules(
  List<Map<String, dynamic>> methods,
) {
  return methods.where(isQPayMethodAvailable).toList(growable: false);
}

bool _registryHasQPay(List<Map<String, dynamic>> methods) {
  return methods.any((m) => m['id']?.toString() == 'qpay');
}

/// Loads wallet funding methods with registry fallbacks per QPay guide.
Future<List<Map<String, dynamic>>> loadWalletFundingMethods({
  required Future<List<Map<String, dynamic>>> Function({String? type})
      fetchRegistry,
  required Future<List<Map<String, dynamic>>> Function() fetchLegacy,
}) async {
  List<Map<String, dynamic>> registryMethods = [];
  try {
    registryMethods = await fetchRegistry(type: 'wallet');
    if (!_registryHasQPay(registryMethods)) {
      final deliveryMethods = await fetchRegistry(type: 'delivery');
      final qpayOnly = deliveryMethods
          .where((m) => m['id']?.toString() == 'qpay')
          .toList(growable: false);
      if (qpayOnly.isNotEmpty) {
        registryMethods = [...registryMethods, ...qpayOnly];
      }
    }
    if (!_registryHasQPay(registryMethods)) {
      final allMethods = await fetchRegistry();
      final qpayOnly = allMethods
          .where((m) => m['id']?.toString() == 'qpay')
          .toList(growable: false);
      if (qpayOnly.isNotEmpty) {
        registryMethods = [...registryMethods, ...qpayOnly];
      }
    }
  } catch (_) {
    registryMethods = [];
  }

  List<Map<String, dynamic>> methods;
  if (registryMethods.isNotEmpty) {
    methods = registryMethods;
  } else {
    try {
      methods = await fetchLegacy();
    } catch (_) {
      methods = [];
    }
  }

  var filtered = applyQPayAvailabilityRules(
    filterWalletFundingMethods(methods),
  );
  if (filtered.isEmpty) {
    filtered = List<Map<String, dynamic>>.from(kDefaultWalletFundingMethods);
  } else {
    filtered = ensureQPayInWalletMethods(filtered);
  }
  return sortWalletFundingMethods(filtered);
}

/// Builds POST /api/wallet/topup body.
Map<String, dynamic> buildWalletTopupBody({
  required String paymentMethodCode,
  required double amount,
  required String currency,
  Map<String, dynamic>? paymentDetails,
}) {
  return {
    'payment_method_code': paymentMethodCode,
    'amount': amount,
    'currency': currency,
    'payment_details': paymentDetails ?? {},
  };
}

/// Builds POST /api/wallet/withdraw body.
Map<String, dynamic> buildWalletWithdrawBody({
  required String paymentMethodCode,
  required double amount,
  required String currency,
  required int walletId,
  Map<String, dynamic>? paymentDetails,
}) {
  return {
    'wallet_id': walletId,
    'amount': amount,
    'currency': currency,
    'payment_method_code': paymentMethodCode,
    'payment_details': paymentDetails ?? {},
  };
}
