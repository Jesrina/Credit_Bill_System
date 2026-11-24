import 'package:flutter/material.dart';

/// A widget showing the calculation breakdown for an invoice or payment.
///
/// Displays subtotal, tax, and grand total with optional custom labels
/// and a custom total value (useful for payment screens).
class CalculationSummary extends StatelessWidget {
  final double subtotal;
  final double taxAmount;
  final double total;
  final bool showLabels;
  final Map<String, String>? customLabels;
  final double? customTotal;

  const CalculationSummary({
    super.key,
    required this.subtotal,
    required this.taxAmount,
    required this.total,
    this.showLabels = true,
    this.customLabels,
    this.customTotal,
  });

  @override
  Widget build(BuildContext context) {
    final displayTotal = customTotal ?? total;
    final labelSubtotal = customLabels?['subtotal'] ?? 'Subtotal';
    final labelTax = customLabels?['taxAmount'] ?? 'Tax';
    final labelTotal = customLabels?['total'] ?? 'Total';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (showLabels && customLabels?['subtotal'] != null || showLabels)
              _summaryRow(
                context,
                label: labelSubtotal,
                value: '\$${subtotal.toStringAsFixed(2)}',
                color: Colors.grey.shade700,
              ),
            if (showLabels && (customLabels?['taxAmount'] ?? '').isNotEmpty || showLabels)
              _summaryRow(
                context,
                label: labelTax,
                value: '\$${taxAmount.toStringAsFixed(2)}',
                color: Colors.grey.shade600,
              ),
            const Divider(),
            _summaryRow(
              context,
              label: labelTotal,
              value: '\$${displayTotal.toStringAsFixed(2)}',
              color: Theme.of(context).colorScheme.primary,
              bold: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(
    BuildContext context, {
    required String label,
    required String value,
    required Color color,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
              fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
