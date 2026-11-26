import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hudhud_delivery/core/theme/app_colors.dart';
import 'package:hudhud_delivery/features/payment/utils/qpay_how_to_pay.dart';
import 'package:share_plus/share_plus.dart';

/// Saving the QR, and the steps that make saving worth anything.
///
/// There are TWO All Banks QR screens: the wallet top-up sheet
/// (qpay_qr_sheet.dart) and the order payment screen
/// (payment_initiate_result_screen.dart). A customer paying for food and a
/// customer topping up are the same person with the same phone and the same
/// bank app, so they get the same help — written once, here.
///
/// Writing it twice is how the top-up list and the readiness report both went
/// wrong this week: two copies that agreed until one changed.

/// Saves whatever is inside [boundaryKey] as a picture.
///
/// It captures the RENDERED QR rather than reaching for source bytes, because
/// the payload arrives in three shapes — an image URL, base64 bytes, or a raw
/// value this app renders — and only some of them have bytes to reach for. A
/// save button that worked for some payments and not others, with nothing on
/// screen to say which, would be worse than no button.
class SaveQrButton extends StatefulWidget {
  const SaveQrButton({super.key, required this.boundaryKey});

  final GlobalKey boundaryKey;

  @override
  State<SaveQrButton> createState() => _SaveQrButtonState();
}

class _SaveQrButtonState extends State<SaveQrButton> {
  var _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final boundary = widget.boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        _sayCouldNotSave();
        return;
      }

      // 3x: a QR captured at screen resolution often stops scanning once a
      // messaging app has compressed it, and that failure looks like a broken
      // code rather than a soft picture.
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        _sayCouldNotSave();
        return;
      }

      // The system sheet, not a direct gallery write: no new native
      // dependency — so this ships as a Shorebird patch rather than waiting
      // on a store release — and the same sheet lets the code be sent to
      // whoever is actually paying.
      await Share.shareXFiles(
        [
          XFile.fromData(
            data.buffer.asUint8List(),
            mimeType: 'image/png',
            name: 'hudhud-payment-qr.png',
          ),
        ],
        subject: 'HudHud payment QR',
      );
    } catch (_) {
      // Saving is a convenience. The code is still on screen and nothing has
      // been charged, so say that rather than looking like a failed payment.
      _sayCouldNotSave();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _sayCouldNotSave() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not save the code. It is still on screen — scan it from here.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _saving ? null : _save,
        icon: _saving
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.download_rounded, size: 18),
        label: Text(_saving ? 'Preparing…' : 'Save QR to Gallery'),
      ),
    );
  }
}

/// The four steps, for someone who has not paid this way before.
///
/// Step 3 earns the whole list. When the QR is on the SAME phone the customer
/// banks from, they cannot scan their own screen; every bank app here offers
/// "pay from gallery" instead. A customer who is not told that concludes the
/// code is broken and abandons the order — silently, after they had already
/// decided to buy.
class HowToPaySteps extends StatelessWidget {
  const HowToPaySteps({
    super.key,
    required this.background,
    required this.border,
    required this.titleColor,
    required this.bodyColor,
    required this.accent,
  });

  final Color background;
  final Color border;
  final Color titleColor;
  final Color bodyColor;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppColors.spaceMD),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppColors.radiusLG),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How to pay',
            style: theme.textTheme.titleSmall?.copyWith(
              color: titleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppColors.spaceSM),
          for (var i = 0; i < kQPayHowToPaySteps.length; i++) ...[
            if (i > 0) const SizedBox(height: AppColors.spaceSM),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppColors.spaceSM),
                Expanded(
                  child: Text(
                    kQPayHowToPaySteps[i],
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: bodyColor,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
