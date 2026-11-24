import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';

/// Convenience extensions to read providers with shorter syntax.
extension ProviderExtensions on BuildContext {
  CustomerProvider get customerProvider =>
      Provider.of<CustomerProvider>(this, listen: false);
  InvoiceProvider get invoiceProvider =>
      Provider.of<InvoiceProvider>(this, listen: false);
}
