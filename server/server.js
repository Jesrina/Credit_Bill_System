const express = require('express');
const Database = require('better-sqlite3');
const cors = require('cors');
const { v4: uuidv4 } = require('uuid');
const Joi = require('joi');
const path = require('path');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 5000;

// Middleware
app.use(cors());
app.use(express.json());

// ==================== SQLite Connection ====================
// SQLite stores everything in a single file: server/credit_bill.db
const dbPath = path.join(__dirname, process.env.SQLITE_DB_PATH || 'credit_bill.db');
const db = new Database(dbPath);

// Enable foreign keys and WAL mode for better concurrency
db.pragma('foreign_keys = ON');
db.pragma('journal_mode = WAL');

// Initialize schema on startup
function initSchema() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS customers (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      email TEXT NOT NULL UNIQUE,
      phone TEXT NOT NULL,
      credit_limit REAL NOT NULL DEFAULT 0.0,
      credit_score REAL NOT NULL DEFAULT 50.0,
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
      is_active INTEGER NOT NULL DEFAULT 1
    );

    CREATE TABLE IF NOT EXISTS invoices (
      id TEXT PRIMARY KEY,
      customer_id TEXT NOT NULL,
      tax_rate REAL NOT NULL DEFAULT 0.0,
      due_date TEXT NOT NULL,
      payment_terms TEXT NOT NULL DEFAULT 'Net 30',
      status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','sent','paid','overdue','cancelled')),
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
      paid_at TEXT NULL,
      notes TEXT NULL,
      FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS bill_items (
      id TEXT PRIMARY KEY,
      invoice_id TEXT NOT NULL,
      product_name TEXT NOT NULL,
      quantity INTEGER NOT NULL DEFAULT 1,
      unit_price REAL NOT NULL DEFAULT 0.0,
      line_total REAL NOT NULL DEFAULT 0.0,
      FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS payments (
      id TEXT PRIMARY KEY,
      invoice_id TEXT NOT NULL,
      customer_id TEXT NOT NULL,
      amount REAL NOT NULL DEFAULT 0.0,
      method TEXT NOT NULL DEFAULT 'cash' CHECK (method IN ('cash','credit_card','bank_transfer','digital_wallet')),
      reference_number TEXT NULL,
      notes TEXT NULL,
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE CASCADE,
      FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE
    );

    CREATE INDEX IF NOT EXISTS idx_invoices_customer ON invoices(customer_id);
    CREATE INDEX IF NOT EXISTS idx_invoices_status ON invoices(status);
    CREATE INDEX IF NOT EXISTS idx_bill_items_invoice ON bill_items(invoice_id);
    CREATE INDEX IF NOT EXISTS idx_payments_invoice ON payments(invoice_id);
  `);
}

initSchema();

// ==================== Validation Schemas ====================
const customerSchema = Joi.object({
  name: Joi.string().min(1).max(255).required(),
  email: Joi.string().email().max(255).required(),
  phone: Joi.string().min(1).max(50).required(),
  creditLimit: Joi.number().min(0).required(),
  creditScore: Joi.number().min(0).max(100).default(50),
  isActive: Joi.boolean().default(true),
});

const invoiceSchema = Joi.object({
  customerId: Joi.string().required(),
  items: Joi.array().items(Joi.object({
    productName: Joi.string().required(),
    quantity: Joi.number().integer().min(1).required(),
    unitPrice: Joi.number().min(0).required(),
  })).min(1).required(),
  taxRate: Joi.number().min(0).max(1).default(0),
  dueDate: Joi.string().isoDate().required(),
  paymentTerms: Joi.string().default('Net 30'),
  status: Joi.string().valid('draft', 'sent', 'paid', 'overdue', 'cancelled').default('sent'),
  notes: Joi.string().allow(null, ''),
});

const paymentSchema = Joi.object({
  invoiceId: Joi.string().required(),
  customerId: Joi.string().required(),
  amount: Joi.number().min(0).required(),
  method: Joi.string().valid('cash', 'credit_card', 'bank_transfer', 'digital_wallet').default('cash'),
  referenceNumber: Joi.string().allow(null, ''),
  notes: Joi.string().allow(null, ''),
});

// ==================== Helpers ====================
function nowIso() {
  return new Date().toISOString().slice(0, 19).replace('T', ' ');
}

function formatCustomer(row) {
  return {
    id: row.id,
    name: row.name,
    email: row.email,
    phone: row.phone,
    creditLimit: parseFloat(row.credit_limit),
    creditScore: parseFloat(row.credit_score),
    createdAt: row.created_at ? new Date(row.created_at).toISOString() : new Date().toISOString(),
    isActive: row.is_active === 1,
  };
}

function formatInvoice(row) {
  return {
    id: row.id,
    customerId: row.customer_id,
    items: [],
    taxRate: parseFloat(row.tax_rate),
    dueDate: row.due_date ? new Date(row.due_date).toISOString() : new Date().toISOString(),
    paymentTerms: row.payment_terms,
    status: row.status,
    createdAt: row.created_at ? new Date(row.created_at).toISOString() : new Date().toISOString(),
    paidAt: row.paid_at ? new Date(row.paid_at).toISOString() : null,
    notes: row.notes,
    customerName: row.customer_name || null,
  };
}

function formatBillItem(row) {
  return {
    id: row.id,
    productName: row.product_name,
    quantity: row.quantity,
    unitPrice: parseFloat(row.unit_price),
    lineTotal: parseFloat(row.line_total),
  };
}

function formatPayment(row) {
  const methodMap = {
    cash: 'cash',
    credit_card: 'creditCard',
    bank_transfer: 'bankTransfer',
    digital_wallet: 'digitalWallet',
  };

  return {
    id: row.id,
    invoiceId: row.invoice_id,
    customerId: row.customer_id,
    amount: parseFloat(row.amount),
    method: methodMap[row.method] || row.method,
    referenceNumber: row.reference_number,
    notes: row.notes,
    createdAt: row.created_at ? new Date(row.created_at).toISOString() : new Date().toISOString(),
  };
}

// ==================== Health Check ====================
app.get('/api/health', async (req, res) => {
  try {
    db.prepare('SELECT 1').get();
    res.json({ status: 'ok', database: 'connected' });
  } catch (err) {
    res.status(500).json({ status: 'error', message: err.message });
  }
});

// ==================== CUSTOMERS ====================

// GET all customers
app.get('/api/customers', (req, res) => {
  try {
    const rows = db.prepare('SELECT * FROM customers ORDER BY name ASC').all();
    res.json(rows.map(formatCustomer));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET single customer
app.get('/api/customers/:id', (req, res) => {
  try {
    const row = db.prepare('SELECT * FROM customers WHERE id = ?').get(req.params.id);
    if (!row) {
      return res.status(404).json({ error: 'Customer not found' });
    }
    res.json(formatCustomer(row));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// CREATE customer
app.post('/api/customers', (req, res) => {
  try {
    const { error, value } = customerSchema.validate(req.body);
    if (error) {
      return res.status(400).json({ error: error.details[0].message });
    }

    const id = uuidv4();
    const now = nowIso();

    try {
      db.prepare(
        `INSERT INTO customers (id, name, email, phone, credit_limit, credit_score, created_at, is_active)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
      ).run(
        id,
        value.name,
        value.email,
        value.phone,
        value.creditLimit,
        value.creditScore,
        now,
        value.isActive ? 1 : 0
      );
    } catch (err) {
      if (err.message && err.message.includes('UNIQUE constraint failed')) {
        return res.status(400).json({ error: 'A customer with this email already exists.' });
      }
      throw err;
    }

    const row = db.prepare('SELECT * FROM customers WHERE id = ?').get(id);
    res.status(201).json(formatCustomer(row));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// UPDATE customer
app.put('/api/customers/:id', (req, res) => {
  try {
    const { error, value } = customerSchema.validate(req.body);
    if (error) {
      return res.status(400).json({ error: error.details[0].message });
    }

    const existing = db.prepare('SELECT id FROM customers WHERE id = ?').get(req.params.id);
    if (!existing) {
      return res.status(404).json({ error: 'Customer not found' });
    }

    try {
      db.prepare(
        `UPDATE customers SET name=?, email=?, phone=?, credit_limit=?, credit_score=?, is_active=?
         WHERE id=?`
      ).run(
        value.name,
        value.email,
        value.phone,
        value.creditLimit,
        value.creditScore,
        value.isActive ? 1 : 0,
        req.params.id
      );
    } catch (err) {
      if (err.message && err.message.includes('UNIQUE constraint failed')) {
        return res.status(400).json({ error: 'A customer with this email already exists.' });
      }
      throw err;
    }

    const row = db.prepare('SELECT * FROM customers WHERE id = ?').get(req.params.id);
    res.json(formatCustomer(row));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// DELETE (deactivate) customer
app.delete('/api/customers/:id', (req, res) => {
  try {
    const result = db.prepare('UPDATE customers SET is_active = 0 WHERE id = ?').run(req.params.id);
    if (result.changes === 0) {
      return res.status(404).json({ error: 'Customer not found' });
    }
    res.json({ message: 'Customer deactivated' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET outstanding balance for a customer
app.get('/api/customers/:id/outstanding-balance', (req, res) => {
  try {
    const row = db.prepare(
      `SELECT COALESCE(SUM(inv_calc.total - COALESCE(p.paid, 0)), 0) AS outstanding
       FROM (
         SELECT i.id, i.customer_id, i.status,
                COALESCE(SUM(b.line_total), 0) * (1 + i.tax_rate) AS total
         FROM invoices i
         LEFT JOIN bill_items b ON b.invoice_id = i.id
         WHERE i.customer_id = ?
           AND i.status NOT IN ('paid', 'cancelled')
         GROUP BY i.id, i.customer_id, i.status, i.tax_rate
       ) inv_calc
       LEFT JOIN (
         SELECT invoice_id, SUM(amount) AS paid
         FROM payments GROUP BY invoice_id
       ) p ON p.invoice_id = inv_calc.id`
    ).get(req.params.id);
    res.json({ outstandingBalance: parseFloat(row.outstanding) || 0 });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ==================== INVOICES ====================

// GET all invoices
app.get('/api/invoices', (req, res) => {
  try {
    const rows = db.prepare(
      `SELECT i.*, c.name AS customer_name
       FROM invoices i
       LEFT JOIN customers c ON c.id = i.customer_id
       ORDER BY i.created_at DESC`
    ).all();

    const itemRows = db.prepare('SELECT * FROM bill_items ORDER BY id').all();
    const itemsByInvoice = {};
    for (const item of itemRows) {
      if (!itemsByInvoice[item.invoice_id]) {
        itemsByInvoice[item.invoice_id] = [];
      }
      itemsByInvoice[item.invoice_id].push(formatBillItem(item));
    }

    const formatted = rows.map(row => {
      const inv = formatInvoice(row);
      inv.items = itemsByInvoice[row.id] || [];
      return inv;
    });

    res.json(formatted);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET invoices for a customer
app.get('/api/invoices/customer/:customerId', (req, res) => {
  try {
    const rows = db.prepare(
      'SELECT * FROM invoices WHERE customer_id = ? ORDER BY created_at DESC'
    ).all(req.params.customerId);
    res.json(rows.map(formatInvoice));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET single invoice with items
app.get('/api/invoices/:id', (req, res) => {
  try {
    const invRow = db.prepare('SELECT * FROM invoices WHERE id = ?').get(req.params.id);
    if (!invRow) {
      return res.status(404).json({ error: 'Invoice not found' });
    }

    const itemRows = db.prepare(
      'SELECT * FROM bill_items WHERE invoice_id = ?'
    ).all(req.params.id);

    const invoice = formatInvoice(invRow);
    invoice.items = itemRows.map(formatBillItem);
    res.json(invoice);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// CREATE invoice with items
app.post('/api/invoices', (req, res) => {
  const transaction = db.transaction(() => {
    const { error, value } = invoiceSchema.validate(req.body);
    if (error) {
      return { error: error.details[0].message, status: 400 };
    }

    const id = uuidv4();
    const now = nowIso();
    const dueDate = new Date(value.dueDate).toISOString().slice(0, 19).replace('T', ' ');

    // Calculate subtotal and total
    const subtotal = value.items.reduce((sum, item) => sum + item.quantity * item.unitPrice, 0);
    const taxAmount = subtotal * value.taxRate;
    const total = subtotal + taxAmount;

    db.prepare(
      `INSERT INTO invoices (id, customer_id, tax_rate, due_date, payment_terms, status, created_at, notes)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
    ).run(
      id,
      value.customerId,
      value.taxRate,
      dueDate,
      value.paymentTerms,
      value.status,
      now,
      value.notes || null
    );

    // Insert bill items
    for (const item of value.items) {
      const itemId = uuidv4();
      const lineTotal = item.quantity * item.unitPrice;
      db.prepare(
        `INSERT INTO bill_items (id, invoice_id, product_name, quantity, unit_price, line_total)
         VALUES (?, ?, ?, ?, ?, ?)`
      ).run(itemId, id, item.productName, item.quantity, item.unitPrice, lineTotal);
    }

    const row = db.prepare('SELECT * FROM invoices WHERE id = ?').get(id);
    const invoice = formatInvoice(row);
    invoice.items = value.items.map((item, idx) => ({
      id: `item-${idx}`,
      productName: item.productName,
      quantity: item.quantity,
      unitPrice: item.unitPrice,
      lineTotal: item.quantity * item.unitPrice,
    }));
    return { data: invoice, status: 201 };
  });

  try {
    const result = transaction();
    if (result.error) {
      return res.status(result.status).json({ error: result.error });
    }
    res.status(result.status).json(result.data);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// UPDATE invoice status
app.patch('/api/invoices/:id/status', (req, res) => {
  try {
    const { status } = req.body;
    if (!status || !['draft', 'sent', 'paid', 'overdue', 'cancelled'].includes(status)) {
      return res.status(400).json({ error: 'Valid status is required' });
    }

    const paidAt = status === 'paid' ? nowIso() : null;
    const result = db.prepare(
      'UPDATE invoices SET status = ?, paid_at = ? WHERE id = ?'
    ).run(status, paidAt, req.params.id);

    if (result.changes === 0) {
      return res.status(404).json({ error: 'Invoice not found' });
    }

    res.json({ message: 'Invoice status updated', status });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// DELETE invoice (draft only)
app.delete('/api/invoices/:id', (req, res) => {
  try {
    const row = db.prepare('SELECT status FROM invoices WHERE id = ?').get(req.params.id);
    if (!row) {
      return res.status(404).json({ error: 'Invoice not found' });
    }
    if (row.status !== 'draft') {
      return res.status(400).json({ error: 'Only draft invoices can be deleted' });
    }

    db.prepare('DELETE FROM invoices WHERE id = ?').run(req.params.id);
    res.json({ message: 'Invoice deleted' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ==================== PAYMENTS ====================

// GET bill items for an invoice
app.get('/api/invoices/:invoiceId/items', (req, res) => {
  try {
    const rows = db.prepare(
      'SELECT * FROM bill_items WHERE invoice_id = ? ORDER BY id'
    ).all(req.params.invoiceId);
    res.json(rows.map(formatBillItem));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET payments for an invoice
app.get('/api/invoices/:invoiceId/payments', (req, res) => {
  try {
    const rows = db.prepare(
      'SELECT * FROM payments WHERE invoice_id = ? ORDER BY created_at DESC'
    ).all(req.params.invoiceId);
    res.json(rows.map(formatPayment));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// RECORD a payment
app.post('/api/payments', (req, res) => {
  const transaction = db.transaction(() => {
    const { error, value } = paymentSchema.validate(req.body);
    if (error) {
      return { error: error.details[0].message, status: 400 };
    }

    const id = uuidv4();
    const now = nowIso();

    db.prepare(
      `INSERT INTO payments (id, invoice_id, customer_id, amount, method, reference_number, notes, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
    ).run(
      id,
      value.invoiceId,
      value.customerId,
      value.amount,
      value.method,
      value.referenceNumber || null,
      value.notes || null,
      now
    );

    // Calculate total paid and update invoice status if fully paid
    const paidRow = db.prepare(
      'SELECT COALESCE(SUM(amount), 0) AS total_paid FROM payments WHERE invoice_id = ?'
    ).get(value.invoiceId);
    const invRow = db.prepare(
      `SELECT (COALESCE(SUM(b.line_total), 0) * (1 + i.tax_rate)) AS invoice_total
       FROM invoices i
       LEFT JOIN bill_items b ON b.invoice_id = i.id
       WHERE i.id = ?
       GROUP BY i.id, i.tax_rate`
    ).get(value.invoiceId);

    if (invRow) {
      const invoiceTotal = parseFloat(invRow.invoice_total) || 0;
      const totalPaid = parseFloat(paidRow.total_paid) || 0;

      if (totalPaid >= invoiceTotal && invoiceTotal > 0) {
        db.prepare(
          'UPDATE invoices SET status = ?, paid_at = ? WHERE id = ?'
        ).run('paid', now, value.invoiceId);
      }
    }

    const paymentRow = db.prepare('SELECT * FROM payments WHERE id = ?').get(id);
    return { data: formatPayment(paymentRow), status: 201 };
  });

  try {
    const result = transaction();
    if (result.error) {
      return res.status(result.status).json({ error: result.error });
    }
    res.status(result.status).json(result.data);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ==================== DASHBOARD STATS ====================

app.get('/api/dashboard/stats', (req, res) => {
  try {
    const customerCount = db.prepare('SELECT COUNT(*) AS c FROM customers').get().c;
    const invoiceCount = db.prepare('SELECT COUNT(*) AS c FROM invoices').get().c;
    const paidCount = db.prepare("SELECT COUNT(*) AS c FROM invoices WHERE status = 'paid'").get().c;
    const overdueCount = db.prepare("SELECT COUNT(*) AS c FROM invoices WHERE status = 'overdue'").get().c;

    res.json({
      totalCustomers: customerCount,
      totalInvoices: invoiceCount,
      paidInvoices: paidCount,
      overdueInvoices: overdueCount,
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Start server
app.listen(PORT, () => {
  console.log(`Credit Bill API running on http://localhost:${PORT}`);
  console.log(`SQLite database file: ${dbPath}`);
});

module.exports = app;
