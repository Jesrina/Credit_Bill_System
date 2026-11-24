import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../providers/invoice_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/auth_provider.dart';
import '../models/role.dart';
import '../models/invoice.dart';
import '../models/customer.dart';
import '../models/payment.dart';
import '../extensions/provider_extensions.dart';
import 'package:provider/provider.dart';
import '../widgets/calculation_summary.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _amountController = TextEditingController();
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();
  final _customerPhoneController = TextEditingController();

  String? _selectedInvoiceId;
  Invoice? _selectedInvoice;
  Customer? _selectedCustomer;
  PaymentMethod _selectedMethod = PaymentMethod.cash;
  bool _isProcessing = false;
  bool _sendReceiptViaSms = true;
  bool _sendReceiptViaWhatsapp = false;

  final List<PaymentMethod> _paymentMethods = PaymentMethod.values;

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    _customerPhoneController.dispose();
    super.dispose();
  }

  void _onInvoiceSelected(String? invoiceId) {
    if (invoiceId == null) {
      setState(() {
        _selectedInvoiceId = null;
        _selectedInvoice = null;
        _selectedCustomer = null;
        _amountController.clear();
        _customerPhoneController.clear();
      });
      return;
    }

    setState(() {
      _selectedInvoiceId = invoiceId;
      _selectedInvoice = context.invoiceProvider.invoices.firstWhere(
        (inv) => inv.id == invoiceId,
      );
      _selectedCustomer = context.customerProvider.getCustomerById(
        _selectedInvoice!.customerId,
      );
      _amountController.text =
          context.invoiceProvider.getOutstandingBalance(_selectedInvoiceId!).toStringAsFixed(2);
      _customerPhoneController.text = _selectedCustomer?.phone ?? '';
    });
  }

  Future<void> _recordPayment() async {
    if (_selectedInvoice == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an invoice or credit bill.')),
      );
      return;
    }

    final amount = double.tryParse(_amountController.text) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid payment amount.')),
      );
      return;
    }

    final outstanding =
        context.invoiceProvider.getOutstandingBalance(_selectedInvoice!.id);
    if (amount > outstanding) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Amount (\$${amount.toStringAsFixed(2)}) exceeds outstanding balance (\$${outstanding.toStringAsFixed(2)}).',
          ),
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final phone = _customerPhoneController.text.trim();
      final notesParts = [
        if (_notesController.text.trim().isNotEmpty) _notesController.text.trim(),
        if (_sendReceiptViaSms && phone.isNotEmpty) 'SMS Receipt: $phone',
        if (_sendReceiptViaWhatsapp && phone.isNotEmpty) 'WhatsApp Receipt: $phone',
      ];
      final combinedNotes = notesParts.isEmpty ? null : notesParts.join(' | ');

      await context.invoiceProvider.recordPayment(
        invoiceId: _selectedInvoice!.id,
        customerId: _selectedInvoice!.customerId,
        amount: amount,
        method: _selectedMethod,
        referenceNumber: _referenceController.text.trim().isEmpty
            ? null
            : _referenceController.text.trim(),
        notes: combinedNotes,
      );

      if (mounted) {
        String msg = 'Payment of \$${amount.toStringAsFixed(2)} recorded successfully.';
        if (_sendReceiptViaSms && phone.isNotEmpty) {
          msg += ' SMS receipt queued for $phone.';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(child: Text(msg)),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _isProcessing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to record payment: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Record Payment'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Consumer2<InvoiceProvider, CustomerProvider>(
        builder: (context, invoiceProvider, customerProvider, child) {
          final auth = context.watch<AuthProvider>();
          final isCustomer = auth.currentRole == UserRole.customer;
          Customer? selfCustomer;
          if (isCustomer && auth.currentUser != null) {
            try {
              selfCustomer = customerProvider.getCustomerById(
                customerProvider.customers.firstWhere(
                  (c) => c.email.toLowerCase() == auth.currentUser!.email.toLowerCase(),
                ).id,
              );
            } catch (_) {
              selfCustomer = null;
            }
          }

          final unpaidInvoices = invoiceProvider.invoices.where(
            (inv) => inv.status != InvoiceStatus.paid &&
                inv.status != InvoiceStatus.cancelled &&
                invoiceProvider.getOutstandingBalance(inv.id) > 0 &&
                (selfCustomer == null || inv.customerId == selfCustomer.id),
          ).toList();

          if (unpaidInvoices.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_outline, size: 64, color: Colors.green),
                  const SizedBox(height: 16),
                  Text(
                    'No outstanding credit bills',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'All credit bills are settled and paid in full.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                  ),
                ],
              ),
            );
          }

          final outstanding = _selectedInvoiceId != null
              ? invoiceProvider.getOutstandingBalance(_selectedInvoiceId!)
              : 0.0;
          final payAmount = double.tryParse(_amountController.text) ?? 0.0;
          final remainingBalance = (outstanding - payAmount).clamp(0.0, double.infinity);

          return Form(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Select Invoice / Bill
                  DropdownButtonFormField<String>(
                    initialValue: _selectedInvoiceId,
                    decoration: const InputDecoration(
                      labelText: 'Select Credit Bill / Invoice *',
                      prefixIcon: Icon(Icons.receipt_long),
                    ),
                    items: unpaidInvoices.map((invoice) {
                      final customer = customerProvider.getCustomerById(invoice.customerId);
                      final invOutstanding =
                          invoiceProvider.getOutstandingBalance(invoice.id);
                      return DropdownMenuItem(
                        value: invoice.id,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Bill #${invoice.id.substring(0, 8)} - ${customer?.name ?? 'Unknown Customer'}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Outstanding: \$${invOutstanding.toStringAsFixed(2)} | Mobile: ${customer?.phone ?? 'N/A'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: _onInvoiceSelected,
                    validator: (value) =>
                        value == null ? 'Please select a bill.' : null,
                  ),
                  const SizedBox(height: 16),

                  // Bill & Customer Summary Card
                  if (_selectedInvoice != null) ...[
                    _billSummaryCard(
                      context,
                      invoice: _selectedInvoice!,
                      customer: _selectedCustomer,
                      outstanding: outstanding,
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Payment Amount
                  TextFormField(
                    controller: _amountController,
                    decoration: const InputDecoration(
                      labelText: 'Payment Amount (\$) *',
                      prefixIcon: Icon(Icons.attach_money),
                      hintText: '0.00',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter an amount.';
                      }
                      final parsed = double.tryParse(value);
                      if (parsed == null || parsed <= 0) {
                        return 'Please enter a valid positive amount.';
                      }
                      return null;
                    },
                  ),

                  // Quick Amount Chips
                  if (_selectedInvoice != null && outstanding > 0) ...[
                    const SizedBox(height: 8),
                    _quickAmountChips(outstanding),
                  ],
                  const SizedBox(height: 16),

                  // Payment Method Selector
                  DropdownButtonFormField<PaymentMethod>(
                    initialValue: _selectedMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method *',
                      prefixIcon: Icon(Icons.payment),
                    ),
                    items: _paymentMethods.map((method) {
                      return DropdownMenuItem(
                        value: method,
                        child: Row(
                          children: [
                            Icon(_methodIcon(method), size: 20),
                            const SizedBox(width: 8),
                            Text(_methodName(method)),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (value) => setState(() => _selectedMethod = value!),
                  ),
                  const SizedBox(height: 16),

                  // Reference Number / Transaction ID
                  TextFormField(
                    controller: _referenceController,
                    decoration: InputDecoration(
                      labelText: _selectedMethod == PaymentMethod.digitalWallet
                          ? 'UPI Reference / Transaction ID (optional)'
                          : _selectedMethod == PaymentMethod.cash
                              ? 'Cash Receipt No. (optional)'
                              : 'Reference / Cheque Number (optional)',
                      hintText: _selectedMethod == PaymentMethod.digitalWallet
                          ? 'e.g. 12-digit UPI Txn ID'
                          : 'Transaction ID or receipt number',
                      prefixIcon: const Icon(Icons.tag),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Customer Phone for Receipt
                  TextFormField(
                    controller: _customerPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Customer Mobile Number',
                      hintText: 'e.g. +91 9876543210',
                      prefixIcon: Icon(Icons.phone_android),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Receipt Delivery Options (replacing email verification)
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.receipt,
                                size: 18,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Customer Payment Receipt',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 14),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: const Text('Send SMS Receipt to Customer'),
                            subtitle: Text(
                              _customerPhoneController.text.isNotEmpty
                                  ? 'SMS will be sent to ${_customerPhoneController.text}'
                                  : 'Enter mobile number above',
                              style: const TextStyle(fontSize: 11),
                            ),
                            value: _sendReceiptViaSms,
                            onChanged: (val) {
                              setState(() => _sendReceiptViaSms = val ?? true);
                            },
                          ),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: const Text('Share via WhatsApp'),
                            subtitle: const Text(
                              'Send receipt copy on WhatsApp',
                              style: TextStyle(fontSize: 11),
                            ),
                            value: _sendReceiptViaWhatsapp,
                            onChanged: (val) {
                              setState(() => _sendReceiptViaWhatsapp = val ?? false);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Payment Notes
                  TextFormField(
                    controller: _notesController,
                    decoration: const InputDecoration(
                      labelText: 'Payment Notes (optional)',
                      hintText: 'e.g. Received partial cash payment',
                      prefixIcon: Icon(Icons.note_alt_outlined),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),

                  // Receipt Preview Card
                  if (_selectedInvoice != null && payAmount > 0) ...[
                    _receiptPreviewCard(
                      context,
                      payAmount: payAmount,
                      remainingBalance: remainingBalance,
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Balance Calculation
                  if (_selectedInvoice != null)
                    CalculationSummary(
                      subtotal: payAmount,
                      taxAmount: 0.0,
                      total: payAmount,
                      showLabels: false,
                      customLabels: const {
                        'subtotal': 'Payment Amount',
                        'taxAmount': '',
                        'total': 'Remaining Balance',
                      },
                      customTotal: remainingBalance,
                    ),
                  const SizedBox(height: 28),

                  // Record Payment Button
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      icon: _isProcessing
                          ? const SizedBox()
                          : const Icon(Icons.check_circle_outline),
                      onPressed: _isProcessing ? null : _recordPayment,
                      label: _isProcessing
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Record Payment',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _quickAmountChips(double outstanding) {
    return Wrap(
      spacing: 8,
      children: [
        ActionChip(
          label: Text('Full Pay (\$${outstanding.toStringAsFixed(2)})'),
          avatar: const Icon(Icons.check, size: 16),
          onPressed: () {
            setState(() {
              _amountController.text = outstanding.toStringAsFixed(2);
            });
          },
        ),
        ActionChip(
          label: Text('50% (\$${(outstanding * 0.5).toStringAsFixed(2)})'),
          onPressed: () {
            setState(() {
              _amountController.text = (outstanding * 0.5).toStringAsFixed(2);
            });
          },
        ),
        if (outstanding > 100)
          ActionChip(
            label: Text('\$${(outstanding / 100).floor() * 100}'),
            onPressed: () {
              setState(() {
                _amountController.text =
                    ((outstanding / 100).floor() * 100.0).toStringAsFixed(2);
              });
            },
          ),
      ],
    );
  }

  Widget _billSummaryCard(
    BuildContext context, {
    required Invoice invoice,
    Customer? customer,
    required double outstanding,
  }) {
    final isOverdue = invoice.isOverdue;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Bill Information',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                if (isOverdue)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'OVERDUE',
                      style: TextStyle(
                        color: Colors.red.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _infoRow(
                    'Customer Name',
                    customer?.name ?? 'Unknown',
                  ),
                ),
                Expanded(
                  child: _infoRow(
                    'Phone Number',
                    customer?.phone ?? 'N/A',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _infoRow(
                    'Total Bill Amount',
                    '\$${invoice.total.toStringAsFixed(2)}',
                  ),
                ),
                Expanded(
                  child: _infoRow(
                    'Current Balance Due',
                    '\$${outstanding.toStringAsFixed(2)}',
                    color: isOverdue ? Colors.red : Colors.green.shade800,
                    bold: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _receiptPreviewCard(
    BuildContext context, {
    required double payAmount,
    required double remainingBalance,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long, color: Colors.green, size: 20),
              const SizedBox(width: 8),
              Text(
                'Payment Receipt Preview',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade900,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              Text(
                DateFormat('dd MMM, yyyy').format(DateTime.now()),
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            ],
          ),
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Customer:'),
              Text(
                _selectedCustomer?.name ?? 'Customer',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Payment Mode:'),
              Text(
                _methodName(_selectedMethod),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Amount Paid:'),
              Text(
                '\$${payAmount.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Remaining Bill Balance:'),
              Text(
                '\$${remainingBalance.toStringAsFixed(2)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: remainingBalance > 0 ? Colors.orange.shade800 : Colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _methodName(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.digitalWallet:
        return 'UPI / Digital Wallet (GPay, PhonePe)';
      case PaymentMethod.bankTransfer:
        return 'Bank Transfer (IMPS / NEFT)';
      case PaymentMethod.creditCard:
        return 'Credit / Debit Card';
    }
  }

  IconData _methodIcon(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cash:
        return Icons.payments_outlined;
      case PaymentMethod.digitalWallet:
        return Icons.qr_code_2;
      case PaymentMethod.bankTransfer:
        return Icons.account_balance;
      case PaymentMethod.creditCard:
        return Icons.credit_card;
    }
  }

  Widget _infoRow(String label, String value, {Color? color, bool bold = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            color: color ?? Colors.grey.shade800,
          ),
        ),
      ],
    );
  }
}
