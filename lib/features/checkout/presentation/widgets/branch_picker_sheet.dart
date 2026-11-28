import 'package:flutter/material.dart';

import '../../data/models/branch_option.dart';

/// "Prepared at <branch>" line at checkout, with "Change" when the store has
/// more than one branch to choose from.
class BranchPickupRow extends StatelessWidget {
  const BranchPickupRow({
    super.key,
    required this.branchName,
    required this.options,
    required this.onChange,
  });

  final String branchName;
  final List<BranchOption> options;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(Icons.storefront_outlined,
              size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Prepared at $branchName',
              key: const ValueKey('checkout-branch-name'),
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (options.length > 1)
            TextButton(
              key: const ValueKey('checkout-branch-change'),
              onPressed: onChange,
              child: const Text('Change'),
            ),
        ],
      ),
    );
  }
}

/// Lets the customer pick another branch. Closed / busy branches are listed
/// but cannot be picked. Returns the picked branch, or null.
Future<BranchOption?> showBranchPickerSheet(
  BuildContext context, {
  required List<BranchOption> options,
  required int? selectedId,
}) {
  return showModalBottomSheet<BranchOption>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Choose a branch', style: theme.textTheme.titleMedium),
            ),
            for (final option in options)
              ListTile(
                key: ValueKey('branch-option-${option.id}'),
                enabled: option.acceptingOrders,
                leading: Icon(
                  option.id == selectedId
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: Text(option.name),
                subtitle: Text(_subtitle(option)),
                onTap: option.acceptingOrders
                    ? () => Navigator.of(sheetContext).pop(option)
                    : null,
              ),
          ],
        ),
      );
    },
  );
}

String _subtitle(BranchOption option) {
  final parts = <String>[
    if (option.distanceKm != null)
      '${option.distanceKm!.toStringAsFixed(1)} km away',
    if (!option.acceptingOrders)
      option.state == 'closed' ? 'Closed now' : 'Busy now',
    if (option.acceptingOrders && option.recommended) 'Nearest open',
  ];
  return parts.join(' · ');
}
