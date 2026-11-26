/// What to tell someone paying by QR for the first time.
///
/// Kept out of the widget so it can be asserted on. Step 3 is the one that
/// earns the whole list: when the QR is on the SAME phone the customer banks
/// from, they cannot scan their own screen. Every bank app here offers "pay
/// from gallery" instead, and a customer who is not told that assumes the
/// code is broken and gives up — after they have decided to buy.
const List<String> kQPayHowToPaySteps = <String>[
  'Save this QR code to your gallery, or keep this screen open.',
  'Open your bank or wallet app — CBE, Telebirr, Awash, Dashen or any '
      'Ethiopian bank.',
  'Choose Scan QR, or Pay from gallery and select the saved image.',
  'Confirm the payment in your banking app. This screen updates on its own.',
];
