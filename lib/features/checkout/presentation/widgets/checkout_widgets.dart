import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/l10n/context_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money_format.dart';
import '../../../payment/presentation/widgets/payment_widgets.dart';

class CheckoutHeroHeader extends StatelessWidget {
  final int itemCount;
  final double subtotal;

  /// Phase 3 market currency; null/ETB keeps the original `ETB x.xx`.
  final String? currency;

  const CheckoutHeroHeader({
    super.key,
    required this.itemCount,
    required this.subtotal,
    this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, topInset, 20, 28),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primaryColor,
            AppColors.primaryDarkColor,
          ],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Almost there!',
            style: TextStyle(
              color: AppColors.lightOnPrimary.withValues(alpha: 0.85),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Review & place order',
            style: TextStyle(
              color: AppColors.lightOnPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.lightOnPrimary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: AppColors.lightOnPrimary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                _HeroStat(
                  icon: Icons.shopping_bag_outlined,
                  label: '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                ),
                Container(
                  width: 1,
                  height: 28,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  color: AppColors.lightOnPrimary.withValues(alpha: 0.25),
                ),
                _HeroStat(
                  icon: Icons.payments_outlined,
                  label: formatMoneyAmount(subtotal, currency: currency),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroStat({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Icon(icon, color: AppColors.lightOnPrimary, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.lightOnPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class CheckoutSectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  final Color? accentColor;

  const CheckoutSectionCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.child,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = accentColor ?? AppColors.primaryColor;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? AppColors.darkBorder
              : AppColors.lightBorder.withValues(alpha: 0.8),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: AppColors.primaryColor.withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ],
      ),
    );
  }
}

class CheckoutProductCard extends StatelessWidget {
  final String productId;
  final String productName;
  final String productImage;
  final int quantity;
  final double price;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onRemove;

  /// Phase 3 market currency; null/ETB keeps the original output.
  final String? currency;

  const CheckoutProductCard({
    super.key,
    required this.productId,
    required this.productName,
    required this.productImage,
    required this.quantity,
    required this.price,
    this.onIncrement,
    this.onDecrement,
    this.onRemove,
    this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lineTotal = price * quantity;
    final editable = onIncrement != null && onDecrement != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: productImage.startsWith('http')
                    ? Image.network(
                        productImage,
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 72,
                          height: 72,
                          color: scheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.fastfood_rounded,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : Container(
                        width: 72,
                        height: 72,
                        color: scheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.fastfood_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${formatMoneyAmount(price, currency: currency)} each',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatMoneyAmount(lineTotal, currency: currency),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: scheme.error.withValues(alpha: 0.85),
                    size: 22,
                  ),
                  tooltip: 'Remove',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
            ],
          ),
          if (editable) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'Quantity',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const Spacer(),
                _QuantityStepper(
                  quantity: quantity,
                  onDecrement: onDecrement!,
                  onIncrement: onIncrement!,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  final int quantity;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _QuantityStepper({
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primaryColor.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepperButton(
            icon: Icons.remove_rounded,
            onPressed: onDecrement,
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 36),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '$quantity',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryColor,
              ),
            ),
          ),
          _StepperButton(
            icon: Icons.add_rounded,
            onPressed: onIncrement,
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _StepperButton({
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 18, color: AppColors.primaryColor),
        ),
      ),
    );
  }
}

class PromoCodeSection extends StatefulWidget {
  final Function(String) onPromoCodeApplied;

  const PromoCodeSection({
    super.key,
    required this.onPromoCodeApplied,
  });

  @override
  State<PromoCodeSection> createState() => _PromoCodeSectionState();
}

class _PromoCodeSectionState extends State<PromoCodeSection> {
  final TextEditingController _promoController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primaryColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Icon(
              Icons.local_offer_outlined,
              color: AppColors.primaryColor.withValues(alpha: 0.85),
              size: 22,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _promoController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: 'Enter promo code',
                hintStyle: TextStyle(color: scheme.onSurfaceVariant),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: FilledButton(
              onPressed: () {
                if (_promoController.text.isNotEmpty) {
                  widget.onPromoCodeApplied(_promoController.text.trim());
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                foregroundColor: AppColors.lightOnPrimary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Apply',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }
}

class DeliveryAddressSection extends StatelessWidget {
  final String currentAddress;
  final VoidCallback onChangeAddress;

  const DeliveryAddressSection({
    super.key,
    required this.currentAddress,
    required this.onChangeAddress,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primaryColor.withValues(alpha: 0.08),
            AppColors.secondaryColor.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primaryColor.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delivery_dining_rounded,
              color: AppColors.primaryColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delivery address',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  currentAddress,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: onChangeAddress,
            icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
            label: Text(context.l10n.actionChange),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryColor,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Add order note" as a single line; the field opens only when tapped.
///
/// Most orders have no note, so the open field was a full card of empty space
/// on checkout. A note that is already typed keeps the field open.
class NotesSection extends StatefulWidget {
  final TextEditingController notesController;

  const NotesSection({
    super.key,
    required this.notesController,
  });

  @override
  State<NotesSection> createState() => _NotesSectionState();
}

class _NotesSectionState extends State<NotesSection> {
  late bool _open = widget.notesController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasNote = widget.notesController.text.trim().isNotEmpty;

    final toggle = InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        if (_open && hasNote) return; // keep a typed note visible
        setState(() => _open = !_open);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            Icon(
              _open ? Icons.edit_note_rounded : Icons.add_circle_outline,
              size: 20,
              color: AppColors.primaryColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _open ? 'Order note' : 'Add order note',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryColor,
                ),
              ),
            ),
            if (!(_open && hasNote))
              Icon(
                _open ? Icons.expand_less : Icons.expand_more,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            toggle,
            if (_open) _field(context, scheme, isDark),
          ],
        ),
      ),
    );
  }

  Widget _field(BuildContext context, ColorScheme scheme, bool isDark) {
    return TextField(
      controller: widget.notesController,
      autofocus: widget.notesController.text.isEmpty,
      minLines: 1,
      maxLines: 3,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Any special instructions for the rider?',
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        filled: true,
        fillColor: isDark
            ? AppColors.darkSurfaceVariant
            : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 8, top: 12),
          child: Icon(
            Icons.sticky_note_2_outlined,
            color: scheme.onSurfaceVariant,
            size: 22,
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      ),
    );
  }
}

class TipSection extends StatefulWidget {
  final Function(double) onTipChanged;
  final double currentTip;

  /// Phase 3 market currency; null/ETB keeps the original output.
  final String? currency;

  const TipSection({
    super.key,
    required this.onTipChanged,
    required this.currentTip,
    this.currency,
  });

  @override
  State<TipSection> createState() => _TipSectionState();
}

class _TipSectionState extends State<TipSection> {
  final TextEditingController _tipController = TextEditingController();
  final List<double> _suggestedTips = [10.0, 20.0, 50.0, 100.0];
  double _selectedTip = 0.0;

  @override
  void initState() {
    super.initState();
    _selectedTip = widget.currentTip;
    _tipController.text =
        _selectedTip > 0 ? _selectedTip.toStringAsFixed(0) : '';
  }

  void _selectTip(double tip) {
    setState(() {
      _selectedTip = tip;
      _tipController.text = tip.toStringAsFixed(0);
    });
    widget.onTipChanged(tip);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _TipChip(
                label: 'No tip',
                selected: _selectedTip == 0,
                onTap: () => _selectTip(0),
              ),
              const SizedBox(width: 8),
              ..._suggestedTips.map(
                (tip) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _TipChip(
                    label: formatMoneyAmount(
                      tip,
                      currency: widget.currency,
                      fractionDigits: 0,
                    ),
                    selected: _selectedTip == tip,
                    onTap: () => _selectTip(tip),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _tipController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
          ],
          decoration: InputDecoration(
            hintText: 'Custom amount',
            hintStyle: TextStyle(color: scheme.onSurfaceVariant),
            filled: true,
            fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            prefixText: moneyPrefix(widget.currency),
            suffixIcon: IconButton(
              icon: const Icon(Icons.check_circle_outline),
              color: AppColors.primaryColor,
              onPressed: () {
                final customTip = double.tryParse(_tipController.text) ?? 0;
                _selectTip(customTip);
              },
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          onSubmitted: (value) {
            _selectTip(double.tryParse(value) ?? 0);
          },
        ),
      ],
    );
  }

  @override
  void dispose() {
    _tipController.dispose();
    super.dispose();
  }
}

class _TipChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TipChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.primaryColor
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? AppColors.lightOnPrimary
                  : Theme.of(context).colorScheme.onSurface,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class OrderSummarySection extends StatelessWidget {
  final double subtotal;
  final double total;
  final double tipAmount;
  final double? deliveryFee;
  final String? formattedDeliveryFee;
  final String? currencyCode;
  final String? currencySymbol;
  final bool deliveryFeeLoading;
  final String? deliveryFeeError;
  final VoidCallback? onRetryDeliveryFee;
  final double? distanceKm;
  final int? estimatedDurationMinutes;

  /// Phase 2 (server quote): original fee shown struck through when the
  /// delivery fee was discounted. Null keeps the pre-Phase-2 rendering.
  final double? deliveryFeeBeforeDiscounts;
  final double couponDiscount;
  final String? couponCode;
  final double pointsDiscount;

  /// Phase 3: the quote's `plus.applied` — label the free delivery as Plus.
  final bool plusFreeDelivery;

  /// Phase 4: the quote's `set.applied` — "HudHud Set: delivery included".
  final bool setDeliveryIncluded;

  /// Optional hint under the delivery row (e.g. HudHud Set limits).
  final String? deliveryNote;

  /// The payment provider's own cut, added on top (Waafi, eDahab).
  ///
  /// Shown with the server's own label and the rate, because "+1%" with no
  /// name on a total reads as being overcharged -- and a customer who
  /// cannot account for a line does not query it, they abandon the order.
  final double paymentServiceCharge;
  final String? paymentServiceChargeLabel;
  final double paymentServiceChargePercent;

  const OrderSummarySection({
    super.key,
    required this.subtotal,
    required this.total,
    this.tipAmount = 0.0,
    this.deliveryFee,
    this.formattedDeliveryFee,
    this.currencyCode,
    this.currencySymbol,
    this.deliveryFeeLoading = false,
    this.deliveryFeeError,
    this.onRetryDeliveryFee,
    this.distanceKm,
    this.estimatedDurationMinutes,
    this.deliveryFeeBeforeDiscounts,
    this.couponDiscount = 0,
    this.couponCode,
    this.pointsDiscount = 0,
    this.plusFreeDelivery = false,
    this.setDeliveryIncluded = false,
    this.deliveryNote,
    this.paymentServiceCharge = 0,
    this.paymentServiceChargeLabel,
    this.paymentServiceChargePercent = 0,
  });

  bool get _deliveryFeeStruck =>
      deliveryFee != null &&
      deliveryFeeBeforeDiscounts != null &&
      deliveryFeeBeforeDiscounts! > deliveryFee! + 0.009;

  /// "1" not "1.00", "1.5" not "1.50" — a rate reads as a rate.
  String _formatPercent(double percent) {
    if (percent == percent.roundToDouble()) {
      return percent.toStringAsFixed(0);
    }
    return percent.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  }

  String _formatAmount(double amount) {
    final symbol = currencySymbol?.trim();
    if (symbol != null && symbol.isNotEmpty) {
      return '$symbol${amount.toStringAsFixed(2)}';
    }
    final code = currencyCode?.trim();
    if (code != null && code.isNotEmpty) {
      return formatMoneyAmount(amount, currency: code);
    }
    return formatMoneyAmount(amount);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final deliveryLabel = setDeliveryIncluded
        ? context.l10n.p5QuoteSetDeliveryIncluded
        : plusFreeDelivery
            ? context.l10n.p3QuotePlusFreeDelivery
            : 'Delivery fee';
    final deliveryReady = !deliveryFeeLoading && deliveryFeeError == null;

    // Delivery status stays visible even collapsed: a missing fee is why the
    // order button is waiting, so it must not hide behind a tap.
    Widget? status;
    if (deliveryFeeLoading) {
      status = Row(
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Calculating delivery fee…',
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      );
    } else if (deliveryFeeError != null) {
      status = Row(
        children: [
          Icon(Icons.info_outline, size: 16, color: scheme.error),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              deliveryFeeError!,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (onRetryDeliveryFee != null)
            TextButton(
              onPressed: onRetryDeliveryFee,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Retry'),
            ),
        ],
      );
    }

    String deliveryAmount() {
      if (deliveryFee != null && deliveryFee! <= 0.009) {
        return _deliveryFeeStruck ? context.l10n.growthFree : 'Free';
      }
      if (!_deliveryFeeStruck && formattedDeliveryFee?.isNotEmpty == true) {
        return formattedDeliveryFee!;
      }
      return deliveryFee != null ? _formatAmount(deliveryFee!) : '—';
    }

    final discount = couponDiscount + pointsDiscount;
    final caption = [
      'Items ${_formatAmount(subtotal)}',
      if (deliveryReady && deliveryFee != null) 'Delivery ${deliveryAmount()}',
      if (discount > 0.009) 'Discount −${_formatAmount(discount)}',
      if (tipAmount > 0) 'Tip ${_formatAmount(tipAmount)}',
    ].join(' · ');

    final breakdown = Column(
      children: [
        _SummaryRow(
          label: 'Subtotal',
          amountLabel: _formatAmount(subtotal),
        ),
        if (deliveryReady)
          _SummaryRow(
            label: deliveryLabel,
            amountLabel: deliveryAmount(),
            struckAmountLabel: _deliveryFeeStruck
                ? _formatAmount(deliveryFeeBeforeDiscounts!)
                : null,
            muted: deliveryFee == null || deliveryFee! <= 0.009,
          ),
        if (deliveryReady &&
            ((deliveryNote?.isNotEmpty ?? false) ||
                distanceKm != null ||
                estimatedDurationMinutes != null))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              [
                if (deliveryNote?.isNotEmpty ?? false) deliveryNote!,
                if (distanceKm != null) '~${distanceKm!.toStringAsFixed(1)} km',
                if (estimatedDurationMinutes != null)
                  '~$estimatedDurationMinutes min',
              ].join(' · '),
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ),
        if (couponDiscount > 0.009)
          _SummaryRow(
            label: couponCode != null && couponCode!.isNotEmpty
                ? context.l10n.growthCouponDiscountWithCode(couponCode!)
                : context.l10n.growthCouponDiscount,
            amountLabel: '−${_formatAmount(couponDiscount)}',
            muted: true,
          ),
        if (pointsDiscount > 0.009)
          _SummaryRow(
            label: context.l10n.growthPointsDiscount,
            amountLabel: '−${_formatAmount(pointsDiscount)}',
            muted: true,
          ),
        if (paymentServiceCharge > 0.009)
          _SummaryRow(
            label: paymentServiceChargePercent > 0
                ? '${paymentServiceChargeLabel ?? 'Payment service charge'}'
                    ' (${_formatPercent(paymentServiceChargePercent)}%)'
                : (paymentServiceChargeLabel ?? 'Payment service charge'),
            amountLabel: _formatAmount(paymentServiceCharge),
          ),
        if (tipAmount > 0)
          _SummaryRow(
            label: 'Tip',
            amountLabel: _formatAmount(tipAmount),
          ),
        Divider(height: 12, color: scheme.outline.withValues(alpha: 0.2)),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? AppColors.darkBorder
              : AppColors.lightBorder.withValues(alpha: 0.8),
        ),
      ),
      child: _SummaryExpander(
        breakdown: breakdown,
        status: status,
        totalBuilder: (expanded) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Total',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const Spacer(),
                Text(
                  _formatAmount(total),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryColor,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
            if (!expanded)
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              ),
            // Without a quote the total is items + tip only; say so.
            if (deliveryFee == null && !deliveryFeeLoading)
              Text(
                context.l10n.checkoutTotalExcludesDelivery,
                style:
                    TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }
}

/// Order summary that shows only the total until tapped.
class _SummaryExpander extends StatefulWidget {
  final Widget breakdown;
  final Widget? status;
  final Widget Function(bool expanded) totalBuilder;

  const _SummaryExpander({
    required this.breakdown,
    required this.status,
    required this.totalBuilder,
  });

  @override
  State<_SummaryExpander> createState() => _SummaryExpanderState();
}

class _SummaryExpanderState extends State<_SummaryExpander> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _expanded = !_expanded),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_expanded) widget.breakdown,
              widget.totalBuilder(_expanded),
              if (widget.status != null) ...[
                const SizedBox(height: 6),
                widget.status!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String amountLabel;
  final bool muted;

  /// Optional original amount rendered with a strikethrough before [amountLabel].
  final String? struckAmountLabel;

  const _SummaryRow({
    required this.label,
    required this.amountLabel,
    this.muted = false,
    this.struckAmountLabel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: muted ? scheme.onSurfaceVariant : scheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (struckAmountLabel != null) ...[
                Text(
                  struckAmountLabel!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                amountLabel,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: muted ? AppColors.successColor : scheme.onSurface,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PaymentMethodGridSection extends StatelessWidget {
  final String? selectedId;
  final ValueChanged<String> onSelected;
  final List<Map<String, dynamic>> methods;
  final bool isLoading;

  const PaymentMethodGridSection({
    super.key,
    required this.selectedId,
    required this.onSelected,
    this.methods = const [],
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const SizedBox(
        height: 112,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final list = methods.isNotEmpty
        ? methods
        : const [
            {'id': 'wallet', 'name': 'Wallet', 'enabled': true},
            {
              'id': 'cash_on_delivery',
              'name': 'Cash on Delivery',
              'enabled': true
            },
            {'id': 'waafi', 'name': 'Waafi Pay', 'enabled': true},
            {'id': 'edahab', 'name': 'eDahab', 'enabled': true},
            {'id': 'sahay', 'name': 'Sahay', 'enabled': true},
            {'id': 'ebirr_kaafi', 'name': 'eBirr (Kaafi)', 'enabled': true},
            {'id': 'ebirr_coop', 'name': 'eBirr (Coop)', 'enabled': true},
          ];

    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final method = list[index];
          final id = method['id'] as String;
          final name = method['name'] as String? ?? id;
          final enabled = method['enabled'] != false;
          final isSelected = selectedId == id;
          final color = PaymentMethodCard.colorForId(id);
          final icon = PaymentMethodCard.iconForId(id);

          return GestureDetector(
            onTap: enabled ? () => onSelected(id) : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              width: 92,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          color.withValues(alpha: 0.18),
                          color.withValues(alpha: 0.08),
                        ],
                      )
                    : null,
                color: isSelected
                    ? null
                    : Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? color
                      : Theme.of(context)
                          .colorScheme
                          .outline
                          .withValues(alpha: 0.2),
                  width: isSelected ? 2 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Opacity(
                opacity: enabled ? 1 : 0.45,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(icon, color: color, size: 22),
                          ),
                          if (isSelected)
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Icon(
                                Icons.check_circle,
                                color: color,
                                size: 14,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? color
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class CheckoutBottomBar extends StatelessWidget {
  final double total;
  final bool isLoading;
  final bool enabled;
  final String? totalLabel;
  final String? confirmLabel;
  final VoidCallback onConfirm;

  /// Phase 3 market currency for the fallback label; null/ETB unchanged.
  final String? currency;

  const CheckoutBottomBar({
    super.key,
    required this.total,
    required this.isLoading,
    required this.onConfirm,
    this.enabled = true,
    this.totalLabel,
    this.confirmLabel,
    this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: isDark ? AppColors.darkShadow : AppColors.lightShadow,
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Total to pay',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    totalLabel ?? formatMoneyAmount(total, currency: currency),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ConfirmOrderButton(
                onPressed: onConfirm,
                isLoading: isLoading,
                enabled: enabled,
                label: confirmLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ConfirmOrderButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool isLoading;
  final bool enabled;
  final String? label;

  const ConfirmOrderButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
    this.enabled = true,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final canTap = enabled && !isLoading;
    return Opacity(
      opacity: canTap || isLoading ? 1 : 0.55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primaryColor, AppColors.primaryDarkColor],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryColor.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: canTap ? onPressed : null,
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 52,
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.lightOnPrimary,
                          ),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_outline,
                              color: AppColors.lightOnPrimary, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            label ?? 'Place Order',
                            style: const TextStyle(
                              color: AppColors.lightOnPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CheckoutSuccessDialog extends StatelessWidget {
  final String orderId;
  final VoidCallback onDone;

  const CheckoutSuccessDialog({
    super.key,
    required this.orderId,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    AppColors.successColor.withValues(alpha: 0.15),
                    AppColors.primaryColor.withValues(alpha: 0.12),
                  ],
                ),
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppColors.successColor,
                size: 52,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Order placed!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your order #$orderId is on its way. We\'ll keep you updated.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onDone,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryColor,
                  foregroundColor: AppColors.lightOnPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Back to shopping',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
