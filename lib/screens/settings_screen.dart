import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/theme_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late SharedPreferences _prefs;

  // ---------- Business / Shop Profile ----------
  String _shopName = 'My Credit Store';
  String _ownerName = 'Store Owner';
  String _shopPhone = '+91 98765 43210';
  String _shopAddress = 'Main Market, City';
  String _upiId = 'store@upi';
  String _gstId = '';

  // ---------- Display & Regional ----------
  String _currency = 'USD';
  String _dateFormat = 'dd/MM/yyyy';

  // ---------- SMS & Mobile Reminders (replacing email) ----------
  bool _notificationsEnabled = true;
  bool _smsReminders = true;
  bool _whatsappReminders = true;
  bool _paymentDueReminders = true;

  // ---------- Credit & Invoice Defaults ----------
  double _defaultTaxRate = 0.0;
  int _defaultPaymentTerms = 30;
  String _invoicePrefix = 'BILL';
  bool _creditLimitWarning = true;

  // ---------- Data & Backup ----------
  bool _autoBackup = false;

  // ---------- Keys ----------
  static const String _keyShopName = 'settings_shop_name';
  static const String _keyOwnerName = 'settings_owner_name';
  static const String _keyShopPhone = 'settings_shop_phone';
  static const String _keyShopAddress = 'settings_shop_address';
  static const String _keyUpiId = 'settings_upi_id';
  static const String _keyGstId = 'settings_gst_id';

  static const String _keyCurrency = 'settings_currency';
  static const String _keyDateFormat = 'settings_date_format';

  static const String _keyNotifications = 'settings_notifications';
  static const String _keySmsReminders = 'settings_sms_reminders';
  static const String _keyWhatsappReminders = 'settings_whatsapp_reminders';
  static const String _keyPaymentDueReminders = 'settings_payment_due_reminders';

  static const String _keyDefaultTaxRate = 'settings_default_tax_rate';
  static const String _keyDefaultPaymentTerms = 'settings_default_payment_terms';
  static const String _keyInvoicePrefix = 'settings_invoice_prefix';
  static const String _keyCreditLimitWarning = 'settings_credit_limit_warning';
  static const String _keyAutoBackup = 'settings_auto_backup';

  final List<String> _currencies = ['USD', 'INR', 'EUR', 'GBP', 'CAD', 'AUD'];
  final List<String> _dateFormats = [
    'dd/MM/yyyy',
    'MMM dd, yyyy',
    'MM/dd/yyyy',
    'yyyy-MM-dd',
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    _prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _shopName = _prefs.getString(_keyShopName) ?? 'My Credit Store';
      _ownerName = _prefs.getString(_keyOwnerName) ?? 'Store Owner';
      _shopPhone = _prefs.getString(_keyShopPhone) ?? '+91 98765 43210';
      _shopAddress = _prefs.getString(_keyShopAddress) ?? 'Main Market, City';
      _upiId = _prefs.getString(_keyUpiId) ?? 'store@upi';
      _gstId = _prefs.getString(_keyGstId) ?? '';

      _currency = _prefs.getString(_keyCurrency) ?? 'USD';
      _dateFormat = _prefs.getString(_keyDateFormat) ?? 'dd/MM/yyyy';

      _notificationsEnabled = _prefs.getBool(_keyNotifications) ?? true;
      _smsReminders = _prefs.getBool(_keySmsReminders) ?? true;
      _whatsappReminders = _prefs.getBool(_keyWhatsappReminders) ?? true;
      _paymentDueReminders = _prefs.getBool(_keyPaymentDueReminders) ?? true;

      _defaultTaxRate = (_prefs.getDouble(_keyDefaultTaxRate) ?? 0).toDouble();
      _defaultPaymentTerms = _prefs.getInt(_keyDefaultPaymentTerms) ?? 30;
      _invoicePrefix = _prefs.getString(_keyInvoicePrefix) ?? 'BILL';
      _creditLimitWarning = _prefs.getBool(_keyCreditLimitWarning) ?? true;
      _autoBackup = _prefs.getBool(_keyAutoBackup) ?? false;
    });
  }

  Future<void> _saveBool(String key, bool value) async {
    await _prefs.setBool(key, value);
  }

  Future<void> _saveString(String key, String value) async {
    await _prefs.setString(key, value);
  }

  Future<void> _saveDouble(String key, double value) async {
    await _prefs.setDouble(key, value);
  }

  Future<void> _saveInt(String key, int value) async {
    await _prefs.setInt(key, value);
  }

  void _showEditShopDialog() {
    final nameCtrl = TextEditingController(text: _shopName);
    final ownerCtrl = TextEditingController(text: _ownerName);
    final phoneCtrl = TextEditingController(text: _shopPhone);
    final addrCtrl = TextEditingController(text: _shopAddress);
    final upiCtrl = TextEditingController(text: _upiId);
    final gstCtrl = TextEditingController(text: _gstId);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.storefront, color: Colors.indigo),
            SizedBox(width: 8),
            Text('Edit Shop Details'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Shop / Store Name *',
                  prefixIcon: Icon(Icons.store),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ownerCtrl,
                decoration: const InputDecoration(
                  labelText: 'Owner / Contact Name',
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile / WhatsApp Number *',
                  prefixIcon: Icon(Icons.phone),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: upiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Shop UPI ID (for payments)',
                  hintText: 'e.g. store@upi or mobile@paytm',
                  prefixIcon: Icon(Icons.qr_code_2),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addrCtrl,
                decoration: const InputDecoration(
                  labelText: 'Shop Address',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: gstCtrl,
                decoration: const InputDecoration(
                  labelText: 'GSTIN / Tax ID (optional)',
                  prefixIcon: Icon(Icons.receipt_outlined),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              setState(() {
                _shopName = nameCtrl.text.trim().isNotEmpty
                    ? nameCtrl.text.trim()
                    : 'My Credit Store';
                _ownerName = ownerCtrl.text.trim();
                _shopPhone = phoneCtrl.text.trim();
                _shopAddress = addrCtrl.text.trim();
                _upiId = upiCtrl.text.trim();
                _gstId = gstCtrl.text.trim();
              });

              await _saveString(_keyShopName, _shopName);
              await _saveString(_keyOwnerName, _ownerName);
              await _saveString(_keyShopPhone, _shopPhone);
              await _saveString(_keyShopAddress, _shopAddress);
              await _saveString(_keyUpiId, _upiId);
              await _saveString(_keyGstId, _gstId);

              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Shop details saved successfully.'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Billing Data'),
        content: const Text(
          'This will delete all customers, invoices, and payments. '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear All Data'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (confirmed == true) {
      await _prefs.clear();
      await _loadSettings();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All local billing data cleared.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _exportData() async {
    final customersRaw = _prefs.getStringList('customers') ?? const <String>[];
    final invoicesRaw = _prefs.getStringList('invoices') ?? const <String>[];
    final paymentsRaw = _prefs.getStringList('payments') ?? const <String>[];

    final backup = {
      'exportedAt': DateTime.now().toIso8601String(),
      'shopName': _shopName,
      'shopPhone': _shopPhone,
      'customers': customersRaw.map((c) => jsonDecode(c)).toList(),
      'invoices': invoicesRaw.map((i) => jsonDecode(i)).toList(),
      'payments': paymentsRaw.map((p) => jsonDecode(p)).toList(),
    };

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Backup generated: ${(backup['invoices'] as List).length} invoices and '
          '${(backup['customers'] as List).length} customers.',
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
      ),
    );
  }

  Future<void> _resetSettings() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Settings to Defaults'),
        content: const Text(
          'This will restore all default settings. Your customer and invoice records will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (confirmed == true) {
      await _prefs.remove(_keyShopName);
      await _prefs.remove(_keyOwnerName);
      await _prefs.remove(_keyShopPhone);
      await _prefs.remove(_keyShopAddress);
      await _prefs.remove(_keyUpiId);
      await _prefs.remove(_keyGstId);
      await _prefs.remove(_keyCurrency);
      await _prefs.remove(_keyDateFormat);
      await _prefs.remove(_keyNotifications);
      await _prefs.remove(_keySmsReminders);
      await _prefs.remove(_keyWhatsappReminders);
      await _prefs.remove(_keyPaymentDueReminders);
      await _prefs.remove(_keyDefaultTaxRate);
      await _prefs.remove(_keyDefaultPaymentTerms);
      await _prefs.remove(_keyInvoicePrefix);
      await _prefs.remove(_keyCreditLimitWarning);
      await _prefs.remove(_keyAutoBackup);
      await _loadSettings();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Settings restored to defaults.'),
          backgroundColor: Colors.indigo,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ======== 1. Shop / Business Profile ========
          _sectionHeader(context, 'Shop / Business Profile'),
          _card(
            context,
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: colorScheme.primary.withValues(alpha: 0.15),
                  child: Icon(Icons.storefront, color: colorScheme.primary),
                ),
                title: Text(
                  _shopName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text('Owner: $_ownerName | Phone: $_shopPhone'),
                    if (_upiId.isNotEmpty) Text('UPI ID: $_upiId'),
                    if (_shopAddress.isNotEmpty) Text('Address: $_shopAddress'),
                  ],
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit Shop Details',
                  onPressed: _showEditShopDialog,
                ),
              ),
              _divider(),
              _settingsTile(
                context,
                icon: Icons.logout,
                title: 'Sign Out',
                subtitle: 'Log out of Credit Bill System',
                textColor: colorScheme.error,
                iconColor: colorScheme.error,
                onTap: () => Navigator.pushReplacementNamed(
                  context,
                  '/login',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ======== 2. Credit & Billing Defaults ========
          _sectionHeader(context, 'Credit & Billing Defaults'),
          _card(
            context,
            children: [
              _settingsTile(
                context,
                icon: Icons.currency_rupee,
                title: 'Currency',
                subtitle: 'Default billing currency',
                trailing: DropdownButton<String>(
                  value: _currency,
                  underline: const SizedBox(),
                  isDense: true,
                  items: _currencies.map((currency) {
                    final label = currency == 'INR'
                        ? '₹ INR'
                        : currency == 'USD'
                            ? '\$ USD'
                            : currency;
                    return DropdownMenuItem(
                      value: currency,
                      child: Text(label),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _currency = value);
                      _saveString(_keyCurrency, value);
                    }
                  },
                ),
              ),
              _divider(),
              _settingsTile(
                context,
                icon: Icons.percent_outlined,
                title: 'Default Tax Rate (GST/VAT)',
                subtitle: '${_defaultTaxRate.toStringAsFixed(0)}% tax applied to new bills',
                trailing: SizedBox(
                  width: 90,
                  child: DropdownButton<double>(
                    value: _defaultTaxRate,
                    underline: const SizedBox(),
                    isDense: true,
                    items: [0, 5, 12, 18, 28].map((rate) {
                      return DropdownMenuItem(
                        value: rate.toDouble(),
                        child: Text('${rate.toInt()}%'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _defaultTaxRate = value);
                        _saveDouble(_keyDefaultTaxRate, value);
                      }
                    },
                  ),
                ),
              ),
              _divider(),
              _settingsTile(
                context,
                icon: Icons.event_available,
                title: 'Default Credit Due Days',
                subtitle: '$_defaultPaymentTerms days credit period for invoices',
                trailing: SizedBox(
                  width: 110,
                  child: DropdownButton<int>(
                    value: _defaultPaymentTerms,
                    underline: const SizedBox(),
                    isDense: true,
                    items: [7, 15, 30, 45, 60, 90].map((days) {
                      return DropdownMenuItem(
                        value: days,
                        child: Text('$days days'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _defaultPaymentTerms = value);
                        _saveInt(_keyDefaultPaymentTerms, value);
                      }
                    },
                  ),
                ),
              ),
              _divider(),
              _settingsTile(
                context,
                icon: Icons.receipt_long,
                title: 'Invoice / Bill Prefix',
                subtitle: 'Prefix for generated bill numbers',
                trailing: SizedBox(
                  width: 100,
                  child: DropdownButton<String>(
                    value: ['BILL', 'INV', 'CR', 'REC'].contains(_invoicePrefix)
                        ? _invoicePrefix
                        : 'BILL',
                    underline: const SizedBox(),
                    isDense: true,
                    items: ['BILL', 'INV', 'CR', 'REC'].map((prefix) {
                      return DropdownMenuItem(
                        value: prefix,
                        child: Text(prefix),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _invoicePrefix = value);
                        _saveString(_keyInvoicePrefix, value);
                      }
                    },
                  ),
                ),
              ),
              _divider(),
              _switchTile(
                context,
                icon: Icons.warning_amber_outlined,
                title: 'Credit Limit Alert',
                subtitle: 'Warn when invoice exceeds customer credit limit',
                value: _creditLimitWarning,
                onChanged: (value) {
                  setState(() => _creditLimitWarning = value);
                  _saveBool(_keyCreditLimitWarning, value);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ======== 3. SMS & Mobile Reminders (replacing Email Reminders) ========
          _sectionHeader(context, 'SMS & Reminders'),
          _card(
            context,
            children: [
              _switchTile(
                context,
                icon: Icons.notifications_outlined,
                title: 'Enable Reminders',
                subtitle: 'Receive bill and payment notifications',
                value: _notificationsEnabled,
                onChanged: (value) {
                  setState(() => _notificationsEnabled = value);
                  _saveBool(_keyNotifications, value);
                },
              ),
              _divider(),
              _switchTile(
                context,
                icon: Icons.sms_outlined,
                title: 'SMS Payment Reminders',
                subtitle: 'Send payment due alerts to customer phone via SMS',
                value: _smsReminders,
                enabled: _notificationsEnabled,
                onChanged: _notificationsEnabled
                    ? (value) {
                        setState(() => _smsReminders = value);
                        _saveBool(_keySmsReminders, value);
                      }
                    : null,
              ),
              _divider(),
              _switchTile(
                context,
                icon: Icons.chat_outlined,
                title: 'WhatsApp Reminders',
                subtitle: 'Send bill summary & receipts to customer WhatsApp',
                value: _whatsappReminders,
                enabled: _notificationsEnabled,
                onChanged: _notificationsEnabled
                    ? (value) {
                        setState(() => _whatsappReminders = value);
                        _saveBool(_keyWhatsappReminders, value);
                      }
                    : null,
              ),
              _divider(),
              _switchTile(
                context,
                icon: Icons.schedule_outlined,
                title: 'Due Date Alerts',
                subtitle: 'Notify shopkeeper before bills become overdue',
                value: _paymentDueReminders,
                enabled: _notificationsEnabled,
                onChanged: _notificationsEnabled
                    ? (value) {
                        setState(() => _paymentDueReminders = value);
                        _saveBool(_keyPaymentDueReminders, value);
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ======== 4. Appearance & Regional ========
          _sectionHeader(context, 'Appearance & Regional'),
          _card(
            context,
            children: [
              _settingsTile(
                context,
                icon: Icons.brightness_6_outlined,
                title: 'Theme Mode',
                subtitle: _themeModeName(themeProvider.themeMode),
                trailing: DropdownButton<ThemeMode>(
                  value: themeProvider.themeMode,
                  underline: const SizedBox(),
                  isDense: true,
                  items: const [
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: Text('Light'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: Text('Dark'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: Text('System'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      themeProvider.setThemeMode(value);
                    }
                  },
                ),
              ),
              _divider(),
              _settingsTile(
                context,
                icon: Icons.calendar_today,
                title: 'Date Format',
                subtitle: 'Format used for invoice and payment dates',
                trailing: DropdownButton<String>(
                  value: _dateFormat,
                  underline: const SizedBox(),
                  isDense: true,
                  items: _dateFormats.map((format) {
                    return DropdownMenuItem(
                      value: format,
                      child: Text(format),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _dateFormat = value);
                      _saveString(_keyDateFormat, value);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ======== 5. Data & Backup ========
          _sectionHeader(context, 'Data & Backup'),
          _card(
            context,
            children: [
              _switchTile(
                context,
                icon: Icons.backup_outlined,
                title: 'Auto Backup',
                subtitle: 'Periodically back up records locally',
                value: _autoBackup,
                onChanged: (value) {
                  setState(() => _autoBackup = value);
                  _saveBool(_keyAutoBackup, value);
                },
              ),
              _divider(),
              _settingsTile(
                context,
                icon: Icons.download_outlined,
                title: 'Export Backup',
                subtitle: 'Export customers, invoices and payments as JSON',
                onTap: _exportData,
              ),
              _divider(),
              _settingsTile(
                context,
                icon: Icons.delete_forever_outlined,
                title: 'Clear All Data',
                subtitle: 'Delete all customer and invoice records',
                textColor: colorScheme.error,
                iconColor: colorScheme.error,
                onTap: _clearAllData,
              ),
              _divider(),
              _settingsTile(
                context,
                icon: Icons.restore_outlined,
                title: 'Reset Settings',
                subtitle: 'Restore settings to default values',
                onTap: _resetSettings,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ======== 6. About Credit Bill System ========
          _sectionHeader(context, 'About'),
          _card(
            context,
            children: [
              _settingsTile(
                context,
                icon: Icons.info_outline,
                title: 'Credit Bill System',
                subtitle: 'Multi-platform credit billing and khata ledger',
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'v1.0.0',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  String _themeModeName(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System';
    }
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 0, 10),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
              letterSpacing: 0.3,
            ),
      ),
    );
  }

  Widget _card(BuildContext context, {required List<Widget> children}) {
    return Card(
      elevation: 0,
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Column(children: children),
    );
  }

  Widget _divider() {
    return const Divider(height: 1, indent: 16, endIndent: 16);
  }

  Widget _settingsTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    Color? textColor,
    Color? iconColor,
    VoidCallback? onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(
        icon,
        color: iconColor ?? colorScheme.primary,
        size: 24,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: textColor ?? colorScheme.onSurface,
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 13,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }

  Widget _switchTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
    bool enabled = true,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(
        icon,
        color: enabled ? colorScheme.primary : colorScheme.onSurfaceVariant,
        size: 24,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: enabled
              ? colorScheme.onSurface
              : colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 13,
          color: enabled
              ? colorScheme.onSurfaceVariant
              : colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
      ),
      enabled: enabled,
    );
  }
}
