import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../extensions/provider_extensions.dart';
import 'package:provider/provider.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/bill_item.dart';
import '../models/inventory_item.dart';
import '../providers/inventory_provider.dart';

import '../services/invoice_template_service.dart';

class CreateInvoiceScreen extends StatefulWidget {
  const CreateInvoiceScreen({super.key});

  @override
  State<CreateInvoiceScreen> createState() => _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends State<CreateInvoiceScreen> {
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedCustomerId;
  Customer? _selectedCustomer;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  String _paymentTerms = 'Net 30';
  bool _isSaving = false;
  // inventory item id -> selected quantity
  final Map<String, int> _selectedInventoryQty = {};

  final List<String> _paymentTermsOptions = ['Net 15', 'Net 30', 'Net 45', 'Net 60'];



  Future<void> _saveInvoice() async {
    if (_selectedCustomerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a customer.')),
      );
      return;
    }

    final amount = double.tryParse(_amountController.text) ?? 0.0;
    final hasInventory = _selectedInventoryQty.values.any((q) => q > 0);
    if (amount <= 0 && !hasInventory) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one inventory item or enter a credit amount.')),
      );
      return;
    }

    final customer = _selectedCustomer!;
    final outstandingBalance =
        context.invoiceProvider.getCustomerOutstandingBalance(customer.id);
    final newAmount = context.invoiceProvider.draftTotal;

    if (outstandingBalance > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cannot create new credit: this customer has an unpaid balance of '
            '\$${outstandingBalance.toStringAsFixed(2)}. Please settle the existing credit first.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!context.invoiceProvider.canCustomerAfford(customer, newAmount)) {
      final remaining = customer.creditLimit - outstandingBalance;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Credit limit exceeded! Remaining credit: \$${remaining.toStringAsFixed(2)}',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    context.invoiceProvider.clearDraft();
    context.invoiceProvider.setDraftCustomerId(_selectedCustomerId!);
    context.invoiceProvider.setDraftDueDate(_dueDate);
    context.invoiceProvider.setDraftPaymentTerms(_paymentTerms);
    context.invoiceProvider.setDraftTaxRate(0.0);
    context.invoiceProvider.setDraftNotes(_notesController.text);

    // Add selected inventory items as bill items.
    final invProvider = context.read<InventoryProvider>();
    for (final entry in _selectedInventoryQty.entries) {
      if (entry.value <= 0) continue;
      final item = invProvider.getById(entry.key);
      if (item == null) continue;
      context.invoiceProvider.addDraftItem(
        BillItem(productName: item.name, quantity: entry.value, unitPrice: item.unitPrice),
      );
    }
    // Optional additional credit amount.
    if (amount > 0) {
      context.invoiceProvider.addDraftItem(
        BillItem(productName: 'Credit Bill', quantity: 1, unitPrice: amount),
      );
    }

    final invoice = await context.invoiceProvider.saveDraft(status: InvoiceStatus.sent);

    setState(() => _isSaving = false);

    if (invoice != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Invoice created: #${invoice.id.substring(0, 8)}'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    } else if (mounted) {
      final err = context.invoiceProvider.error ?? 'Failed to save invoice.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Widget _inventorySelectionSection(BuildContext context) {
    final invProvider = context.watch<InventoryProvider>();
    final items = invProvider.items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.inventory_2, size: 20),
            const SizedBox(width: 8),
            const Text('Inventory Items', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: items.isEmpty ? null : () => _showInventoryPicker(context, items),
              icon: const Icon(Icons.add_shopping_cart, size: 18),
              label: const Text('Add from Inventory'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_selectedInventoryQty.isEmpty)
          Text(
            'No inventory items selected. Tap "Add from Inventory" to add products.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          )
        else
          ..._selectedInventoryQty.entries.map((entry) {
            final item = invProvider.getById(entry.key);
            if (item == null) return const SizedBox.shrink();
            final qty = entry.value;
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('\$${item.unitPrice.toStringAsFixed(2)} × $qty = \$${(item.unitPrice * qty).toStringAsFixed(2)}',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                      onPressed: () {
                        setState(() {
                          final cur = _selectedInventoryQty[entry.key] ?? 1;
                          if (cur <= 1) {
                            _selectedInventoryQty.remove(entry.key);
                          } else {
                            _selectedInventoryQty[entry.key] = cur - 1;
                          }
                        });
                      },
                    ),
                    Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                      onPressed: () {
                        setState(() {
                          _selectedInventoryQty[entry.key] = (entry.value + 1);
                        });
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
                      onPressed: () => setState(() => _selectedInventoryQty.remove(entry.key)),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  void _showInventoryPicker(BuildContext context, List<InventoryItem> items) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Select Inventory Items', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  ...items.map((item) {
                    final selected = _selectedInventoryQty.containsKey(item.id);
                    final qty = _selectedInventoryQty[item.id] ?? 1;
                    return CheckboxListTile(
                      title: Text(item.name),
                      subtitle: Text('\$${item.unitPrice.toStringAsFixed(2)} • Stock: ${item.quantityInStock}'),
                      value: selected,
                      onChanged: (v) {
                        setSheetState(() {});
                        setState(() {
                          if (v == true) {
                            _selectedInventoryQty[item.id] = 1;
                          } else {
                            _selectedInventoryQty.remove(item.id);
                          }
                        });
                      },
                      secondary: selected
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove, size: 18),
                                  onPressed: () {
                                    setSheetState(() {});
                                    setState(() {
                                      final c = _selectedInventoryQty[item.id] ?? 1;
                                      if (c <= 1) {
                                        _selectedInventoryQty.remove(item.id);
                                      } else {
                                        _selectedInventoryQty[item.id] = c - 1;
                                      }
                                    });
                                  },
                                ),
                                Text('$qty'),
                                IconButton(
                                  icon: const Icon(Icons.add, size: 18),
                                  onPressed: () {
                                    setSheetState(() {});
                                    setState(() {
                                      _selectedInventoryQty[item.id] = (_selectedInventoryQty[item.id] ?? 1) + 1;
                                    });
                                  },
                                ),
                              ],
                            )
                          : null,
                    );
                  }),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(sheetCtx),
                    child: const Text('Done'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showTemplateDialog() async {
    final templates = await InvoiceTemplateService.loadTemplates();
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Invoice Templates'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (templates.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No templates saved yet.'),
                  )
                else
                  ...templates.keys.map((name) => ListTile(
                        title: Text(name),
                        subtitle: Text('${templates[name]!.length} items'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            await InvoiceTemplateService.deleteTemplate(name);
                            if (ctx.mounted) Navigator.pop(ctx);
                            _showTemplateDialog();
                          },
                        ),
                        onTap: () {
                          final items = templates[name]!;
                          for (final item in items) {
                            context.invoiceProvider.addDraftItem(item);
                          }
                          setState(() {});
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Loaded template: $name'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        },
                      )),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.save),
                  title: const Text('Save current items as template'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _saveAsTemplate();
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveAsTemplate() async {
    final items = context.invoiceProvider.draftItems;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add items before saving a template.')),
      );
      return;
    }

    final nameController = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Template'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'Template Name',
            hintText: 'e.g. Standard Invoice',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, nameController.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (name != null && name.isNotEmpty) {
      await InvoiceTemplateService.saveTemplate(name, items);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Template "$name" saved.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Invoice'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.library_books),
            tooltip: 'Invoice Templates',
            onPressed: _showTemplateDialog,
          ),
        ],
      ),
      body: Consumer2<CustomerProvider, InvoiceProvider>(
        builder: (context, customerProvider, invoiceProvider, child) {
          final customers = customerProvider.customers;

          return Form(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCustomerId,
                    decoration: const InputDecoration(
                      labelText: 'Select Customer *',
                      prefixIcon: Icon(Icons.person),
                    ),
                    items: customers.map((customer) {
                      return DropdownMenuItem(
                        value: customer.id,            
                        child: Text(customer.name),
                      );
                    }).toList(),
                    onChanged: (initialValue) {
                      setState(() {
                        _selectedCustomerId = initialValue;
                        _selectedCustomer =
                            customerProvider.getCustomerById(initialValue!);
                      });
                      context.invoiceProvider.setDraftCustomerId(initialValue!);
                    },
                    validator: (initialValue) =>
                        initialValue == null ? 'Please select a customer.' : null,
                  ),
                  const SizedBox(height: 16),

                  if (_selectedCustomer != null) ...[
                    _customerCreditInfo(context, _selectedCustomer!),
                    const SizedBox(height: 16),
                  ],

                  TextFormField(
                    controller: _amountController,
                    decoration: const InputDecoration(
                      labelText: 'Credit Amount (\$) *',
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 16),

                  _inventorySelectionSection(context),
                  const SizedBox(height: 16),

                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('Due Date'),
                    subtitle: Text(DateFormat('MMM dd, yyyy').format(_dueDate)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _dueDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => _dueDate = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 8),

                  DropdownButtonFormField<String>(
                    initialValue: _paymentTerms,
                    decoration: const InputDecoration(
                      labelText: 'Payment Terms',
                      prefixIcon: Icon(Icons.schedule),
                    ),
                    items: _paymentTermsOptions.map((term) {
                      return DropdownMenuItem(value: term, child: Text(term));          
                    }).toList(),
                    onChanged: (initialValue) {
                      setState(() => _paymentTerms = initialValue!);
                    },
                  ),
                  const SizedBox(height: 24),

                  const SizedBox(height: 24),

                  TextFormField(
                    controller: _notesController,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      hintText: 'Any special terms or notes...',
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 32),

                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _saveInvoice,
                      child: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Create Invoice',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _customerCreditInfo(BuildContext context, Customer customer) {
    final outstandingBalance =
        context.invoiceProvider.getCustomerOutstandingBalance(customer.id);
    final remainingCredit = customer.creditLimit - outstandingBalance;
    final isOverLimit = remainingCredit < 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isOverLimit ? Colors.red.shade50 : Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isOverLimit ? Colors.red.shade200 : Colors.blue.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOverLimit ? Icons.warning : Icons.info,
                color: isOverLimit ? Colors.red.shade700 : Colors.blue.shade700,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isOverLimit ? 'Credit Limit Warning' : 'Credit Information',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isOverLimit ? Colors.red.shade700 : Colors.blue.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _creditInfoItem(
                  'Credit Limit',
                  NumberFormat.currency(
                    locale: 'en_US',
                    symbol: '\$',
                  ).format(customer.creditLimit),
                ),
              ),
              Expanded(
                child: _creditInfoItem(
                  'Outstanding',
                  NumberFormat.currency(
                    locale: 'en_US',
                    symbol: '\$',
                  ).format(outstandingBalance),
                ),
              ),
              Expanded(
                child: _creditInfoItem(
                  'Remaining',
                  NumberFormat.currency(
                    locale: 'en_US',
                    symbol: '\$',
                  ).format(remainingCredit.clamp(0, double.infinity)),
                  color: isOverLimit ? Colors.red : Colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _creditInfoItem(String label, String initialValue, {Color? color}) {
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
          initialValue,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color ?? Colors.grey.shade800,
          ),
        ),
      ],
    );
  }
}
