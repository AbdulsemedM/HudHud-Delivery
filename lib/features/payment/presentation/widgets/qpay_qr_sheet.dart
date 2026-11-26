import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hudhud_delivery/core/theme/app_colors.dart';
import 'package:hudhud_delivery/core/utils/payment_poller.dart';
import 'package:hudhud_delivery/core/utils/qpay_qr_payload.dart';
import 'package:hudhud_delivery/features/login/presentation/theme/auth_screen_colors.dart';
import 'package:hudhud_delivery/features/payment/model/payment_status_result.dart';
import 'package:hudhud_delivery/features/payment/utils/qpay_how_to_pay.dart';
import 'package:qr_flutter/qr_flutter.dart';

enum QPayFlowContext { walletTopUp }

enum QPaySheetResult { completed, expired, failed, unavailable, dismissed }

Future<QPaySheetResult?> showQPayQrSheet(
  BuildContext context, {
  required int paymentId,
  required String qrCode,
  String? amount,
  String? currency,
  QPayFlowContext flowContext = QPayFlowContext.walletTopUp,
}) {
  return showModalBottomSheet<QPaySheetResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: true,
    enableDrag: true,
    builder: (ctx) => _QPayQrSheet(
      paymentId: paymentId,
      qrCode: qrCode,
      amount: amount,
      currency: currency,
      flowContext: flowContext,
    ),
  );
}

class _QPayQrSheet extends StatefulWidget {
  const _QPayQrSheet({
    required this.paymentId,
    required this.qrCode,
    this.amount,
    this.currency,
    required this.flowContext,
  });

  final int paymentId;
  final String qrCode;
  final String? amount;
  final String? currency;
  final QPayFlowContext flowContext;

  @override
  State<_QPayQrSheet> createState() => _QPayQrSheetState();
}

class _QPayQrSheetState extends State<_QPayQrSheet> {
  PaymentPoller? _poller;
  var _checking = false;

  /// Wraps the QR so it can be captured as a picture whatever form it
  /// arrived in -- a URL, base64 bytes, or a raw value this app renders.
  /// Saving only the cases we happen to have bytes for would mean a button
  /// that works for some payments and not others, with nothing on screen to
  /// say which.
  final _qrBoundaryKey = GlobalKey();

  var _saving = false;

  /// The window this screen will keep checking for, counted down.
  ///
  /// Not decorative: PaymentPoller gives up after
  /// PaymentPollSchedule.totalDuration
  /// and the sheet closes as expired. A customer who has switched to their
  /// bank app deserves to know how long they have, rather than returning to a
  /// screen that gave up without saying so.
  late final DateTime _deadline;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Not "now + 5 minutes" written out again here: PaymentPollSchedule is
    // what the poller itself gives up by, so the countdown is read from the
    // same place. A timer that drifts from the real deadline is worse than
    // no timer -- it either closes the sheet while the clock still shows
    // time left, or sits at 0:00 while the poll is still running.
    _deadline = PaymentPollSchedule.deadlineFrom(DateTime.now());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _poller = PaymentPoller.startWalletTopUp(
      paymentId: widget.paymentId,
      onStatus: (_) {
        if (!mounted) return;
        setState(() => _checking = true);
      },
      onTerminal: _handleTerminal,
      onFatalError: (_) => _pop(QPaySheetResult.unavailable),
      onTimeout: () {
        if (!mounted) return;
        _pop(QPaySheetResult.expired);
      },
    );
  }

  void _handleTerminal(PaymentStatusResult result) {
    if (!mounted) return;
    if (result.isWalletTopUpSettled) {
      _pop(QPaySheetResult.completed);
      return;
    }
    final qpay = result.qpayStatus?.toUpperCase();
    if (qpay == 'EXPIRED' || result.status == 'expired') {
      _pop(QPaySheetResult.expired);
      return;
    }
    _pop(QPaySheetResult.failed);
  }

  void _pop(QPaySheetResult result) {
    _poller?.stop();
    _tick?.cancel();
    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  @override
  void dispose() {
    _poller?.stop();
    _tick?.cancel();
    super.dispose();
  }

  String get _remaining {
    var left = _deadline.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    final minutes = left.inMinutes;
    final seconds = left.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  double get _elapsedFraction {
    final total = PaymentPollSchedule.totalDuration.inMilliseconds;
    if (total <= 0) return 0;
    final left = _deadline.difference(DateTime.now()).inMilliseconds;
    return (left / total).clamp(0.0, 1.0);
  }

  /// Hands the QR to the system sheet, where "Save Image" puts it in the
  /// gallery and the same sheet can send it to whoever is paying.
  ///
  /// It captures the rendered QR rather than reaching for source bytes,
  /// because the three payload kinds do not all have bytes to reach for. The
  /// capture is at 3x so the saved picture is still scannable after a
  /// messaging app has compressed it -- a QR saved at screen resolution and
  /// sent on often will not scan, and the failure looks like a broken code
  /// rather than a soft picture.
  Future<void> _saveQr() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final boundary = _qrBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        _sayCouldNotSave();
        return;
      }

      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        _sayCouldNotSave();
        return;
      }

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
      // Saving is a convenience; the code is still on screen and the payment
      // is unaffected. Say so instead of looking like the payment failed.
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

  String get _title {
    switch (widget.flowContext) {
      case QPayFlowContext.walletTopUp:
        return 'Scan to top up wallet';
    }
  }

  String get _subtitle {
    switch (widget.flowContext) {
      case QPayFlowContext.walletTopUp:
        return 'Pay with CBE, Telebirr, or other Ethiopian banks.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = QPayQrPayload.classify(widget.qrCode);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _poller?.stop();
      },
      child: Container(
        decoration: BoxDecoration(
          color: AuthScreenColors.surfaceOf(context),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppColors.radiusXL),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          AppColors.spaceLG,
          AppColors.spaceMD,
          AppColors.spaceLG,
          AppColors.spaceLG + bottom,
        ),
        // The sheet carries a QR, a countdown, a save button and four steps.
        // On a short phone that is taller than the screen, and an unscrollable
        // Column would clip the steps and the Close button off the bottom --
        // the steps being exactly what a first-time payer needs. Capped at
        // 88% of the height so the sheet still reads as a sheet.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AuthScreenColors.textMutedOf(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: AppColors.spaceMD),
                Text(
                  _title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AuthScreenColors.textPrimaryOf(context),
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: AppColors.spaceSM),
                Text(
                  _subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AuthScreenColors.textSecondaryOf(context),
                      ),
                ),
                const SizedBox(height: AppColors.spaceLG),
                RepaintBoundary(
                  key: _qrBoundaryKey,
                  child: _QrDisplay(payload: payload),
                ),
                const SizedBox(height: AppColors.spaceMD),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 15,
                      color: AuthScreenColors.textMutedOf(context),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Code expires in $_remaining',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AuthScreenColors.textSecondaryOf(context),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: AppColors.spaceSM),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: _elapsedFraction,
                    minHeight: 4,
                    backgroundColor: AuthScreenColors.surfaceBorderOf(context),
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AuthScreenColors.orange),
                  ),
                ),
                const SizedBox(height: AppColors.spaceMD),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : _saveQr,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded, size: 18),
                    label: Text(_saving ? 'Preparing…' : 'Save QR to Gallery'),
                  ),
                ),
                if (widget.amount != null) ...[
                  const SizedBox(height: AppColors.spaceMD),
                  Text(
                    '${widget.amount} ${widget.currency ?? ''}'.trim(),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AuthScreenColors.orange,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              const SizedBox(height: AppColors.spaceMD),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_checking)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AuthScreenColors.orange,
                      ),
                    ),
                  if (_checking) const SizedBox(width: 8),
                  Text(
                    _checking
                        ? 'Waiting for payment…'
                        : 'Checking payment status…',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AuthScreenColors.textMutedOf(context),
                        ),
                  ),
                ],
              ),
              const SizedBox(height: AppColors.spaceMD),
              const _HowToPay(),
              const SizedBox(height: AppColors.spaceLG),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _pop(QPaySheetResult.dismissed),
                  child: const Text('Close'),
                ),
              ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The four steps, written for someone who has not done this before.
///
/// Step 3 is the one that earns the list. "Pay from gallery" is how a person
/// pays when the QR is on the SAME phone they are banking from -- they cannot
/// scan their own screen, and without being told, that is where they give up.
class _HowToPay extends StatelessWidget {
  const _HowToPay();

  static const _steps = kQPayHowToPaySteps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppColors.spaceMD),
      decoration: BoxDecoration(
        color: AuthScreenColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppColors.radiusLG),
        border: Border.all(color: AuthScreenColors.surfaceBorderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How to pay',
            style: theme.textTheme.titleSmall?.copyWith(
              color: AuthScreenColors.textPrimaryOf(context),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppColors.spaceSM),
          for (var i = 0; i < _steps.length; i++) ...[
            if (i > 0) const SizedBox(height: AppColors.spaceSM),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AuthScreenColors.orange.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AuthScreenColors.orange,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppColors.spaceSM),
                Expanded(
                  child: Text(
                    _steps[i],
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AuthScreenColors.textSecondaryOf(context),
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

class _QrDisplay extends StatelessWidget {
  const _QrDisplay({required this.payload});

  final QPayQrPayload payload;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppColors.spaceMD),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppColors.radiusLG),
        border: Border.all(color: AuthScreenColors.surfaceBorderOf(context)),
      ),
      child: SizedBox(
        width: 260,
        height: 260,
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    switch (payload.kind) {
      case QPayQrPayloadKind.imageUrl:
        return CachedNetworkImage(
          imageUrl: payload.displayValue,
          fit: BoxFit.contain,
          errorWidget: (_, __, ___) => const Icon(Icons.broken_image, size: 80),
        );
      case QPayQrPayloadKind.base64Image:
        final bytes = payload.imageBytes;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            Uint8List.fromList(bytes),
            fit: BoxFit.contain,
          );
        }
        return const Icon(Icons.qr_code_2, size: 120);
      case QPayQrPayloadKind.rawValue:
        if (payload.displayValue.isEmpty) {
          return const Icon(Icons.qr_code_2, size: 120);
        }
        return QrImageView(
          data: payload.displayValue,
          version: QrVersions.auto,
          size: 240,
          backgroundColor: Colors.white,
        );
    }
  }
}