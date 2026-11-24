/// Defines the roles available in the Credit Bill System.
enum UserRole {
  merchant,
  customer,
  admin,
}

/// Granular permissions for the Credit Bill System.
enum Permission {
  // Customer management
  viewCustomers,
  createCustomer,
  editCustomer,
  deleteCustomer,

  // Invoice management
  viewInvoices,
  createInvoice,
  editInvoice,
  deleteInvoice,
  exportInvoicePdf,

  // Payment management
  viewPayments,
  recordPayment,
  refundPayment,

  // Reports & analytics
  viewReports,
  exportReports,

  // Reminders
  viewReminders,
  sendReminders,

  // User management (admin only)
  viewUsers,
  createUser,
  editUser,
  deleteUser,

  // Settings
  viewSettings,
  editSettings,
}

/// Maps each role to its set of permissions.
class RolePermissions {
  static const Map<UserRole, Set<Permission>> _permissions = {
    UserRole.merchant: {
      Permission.viewCustomers,
      Permission.createCustomer,
      Permission.editCustomer,
      Permission.viewInvoices,
      Permission.createInvoice,
      Permission.editInvoice,
      Permission.deleteInvoice,
      Permission.exportInvoicePdf,
      Permission.viewPayments,
      Permission.recordPayment,
      Permission.viewReports,
      Permission.exportReports,
      Permission.viewReminders,
      Permission.sendReminders,
      Permission.viewSettings,
      Permission.editSettings,
    },
    UserRole.customer: {
      Permission.viewInvoices,
      Permission.viewPayments,
    },
    UserRole.admin: {
      // Admin has all permissions
      Permission.viewCustomers,
      Permission.createCustomer,
      Permission.editCustomer,
      Permission.deleteCustomer,
      Permission.viewInvoices,
      Permission.createInvoice,
      Permission.editInvoice,
      Permission.deleteInvoice,
      Permission.exportInvoicePdf,
      Permission.viewPayments,
      Permission.recordPayment,
      Permission.refundPayment,
      Permission.viewReports,
      Permission.exportReports,
      Permission.viewReminders,
      Permission.sendReminders,
      Permission.viewUsers,
      Permission.createUser,
      Permission.editUser,
      Permission.deleteUser,
      Permission.viewSettings,
      Permission.editSettings,
    },
  };

  /// Returns the set of permissions for the given role.
  static Set<Permission> forRole(UserRole role) {
    return _permissions[role] ?? {};
  }

  /// Checks whether a role has a specific permission.
  static bool hasPermission(UserRole role, Permission permission) {
    return forRole(role).contains(permission);
  }

  /// Returns a human-readable label for a role.
  static String label(UserRole role) {
    switch (role) {
      case UserRole.merchant:
        return 'Merchant';
      case UserRole.customer:
        return 'Customer';
      case UserRole.admin:
        return 'Admin';
    }
  }

  /// Returns a description for a role.
  static String description(UserRole role) {
    switch (role) {
      case UserRole.merchant:
        return 'Can manage customers, invoices, payments, and view reports.';
      case UserRole.customer:
        return 'Can view their own invoices and payment history.';
      case UserRole.admin:
        return 'Full access including user management and all system features.';
    }
  }
}