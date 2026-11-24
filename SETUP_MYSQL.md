# Connecting the Flutter Frontend to MySQL

## ⚠️ Key Concept

A Flutter app **cannot connect directly to MySQL** (it would expose your database
credentials to anyone who decompiles the app). Instead:

```
Flutter App  ──HTTP──▶  Node.js/Express API  ──SQL──▶  MySQL Database
```

This project now includes:
- `database/schema.sql` — MySQL schema
- `server/` — Node.js + Express backend API
- `lib/services/api_service.dart` — Flutter HTTP service
- `lib/providers/` — Updated to call the API (data cached in memory for sync UI)

---

## Step 1: Set Up MySQL

1. Install MySQL Server if you haven't (https://dev.mysql.com/downloads/).
2. Create the database and tables:

```bash
mysql -u root -p < database/schema.sql
```

3. Create a MySQL user (optional but recommended):

```sql
CREATE USER 'creditbill'@'localhost' IDENTIFIED BY 'your_password';
GRANT ALL PRIVILEGES ON credit_bill_db.* TO 'creditbill'@'localhost';
FLUSH PRIVILEGES;
```

---

## Step 2: Configure and Run the Backend

1. Go to the server folder:

```bash
cd server
```

2. Install dependencies:

```bash
npm install
```

3. Copy the env example and edit it:

```bash
cp .env.example .env
# Edit .env with your MySQL credentials
```

`.env` contents:

```
PORT=5000
DB_HOST=localhost
DB_PORT=3306
DB_USER=root
DB_PASSWORD=your_mysql_password
DB_NAME=credit_bill_db
CORS_ORIGIN=*
```

4. Start the server:

```bash
npm start
```

The API will be available at `http://localhost:5000`.  
Test it: `curl http://localhost:5000/api/health`

---

## Step 3: Configure the Flutter App API URL

Open `lib/services/app_config.dart` and set `apiBaseUrl` to match how your
phone/emulator reaches the backend:

| Target | Value |
|--------|-------|
| Android Emulator | `http://10.0.2.2:5000` |
| iOS Simulator | `http://localhost:5000` |
| Web / physical device | `http://YOUR_COMPUTER_IP:5000` (e.g. `http://192.168.1.42:5000`) |

```dart
class AppConfig {
  static const String apiBaseUrl = 'http://10.0.2.2:5000'; // <-- change this
  ...
}
```

> For a physical Android device on Wi-Fi, use your computer's LAN IP address,
> not `localhost` (the device's `localhost` is itself, not your PC).

---

## Step 4: Run the Flutter App

```bash
flutter pub get
flutter run
```

---

## Project Structure (new/changed files)

```
flutter_application_1/
├── database/
│   └── schema.sql                  # MySQL schema (run this first)
├── server/
│   ├── package.json                # Backend dependencies
│   ├── .env.example                # Backend env template
│   └── server.js                   # Express API + MySQL connection
├── lib/
│   ├── services/
│   │   ├── app_config.dart         # API base URL config
│   │   └── api_service.dart        # HTTP service (calls backend)
│   ├── providers/
│   │   ├── customer_provider.dart  # Now uses API (MySQL)
│   │   └── invoice_provider.dart   # Now uses API (MySQL)
│   ├── models/                     # Customer, Invoice, BillItem, Payment
│   ├── screens/                    # UI screens (unchanged logic)
│   └── main.dart                   # Wires up ApiService + providers
├── android/
│   └── app/src/main/AndroidManifest.xml  # Added INTERNET permission
└── pubspec.yaml                    # Added `http` dependency
```

---

## API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/health` | Health check |
| GET | `/api/customers` | List all customers |
| GET | `/api/customers/:id` | Get one customer |
| POST | `/api/customers` | Create customer |
| PUT | `/api/customers/:id` | Update customer |
| DELETE | `/api/customers/:id` | Deactivate customer |
| GET | `/api/customers/:id/outstanding-balance` | Customer outstanding balance |
| GET | `/api/invoices` | List all invoices |
| GET | `/api/invoices/customer/:id` | Invoices for a customer |
| GET | `/api/invoices/:id` | Get one invoice (+ items) |
| GET | `/api/invoices/:invoiceId/items` | Bill items for an invoice |
| POST | `/api/invoices` | Create invoice + items |
| PATCH | `/api/invoices/:id/status` | Update invoice status |
| DELETE | `/api/invoices/:id` | Delete draft invoice |
| GET | `/api/invoices/:invoiceId/payments` | Payments for an invoice |
| POST | `/api/payments` | Record a payment |
| GET | `/api/dashboard/stats` | Dashboard statistics |

---

## Troubleshooting

**App can't reach the API**
- Make sure the backend is running (`npm start` in `server/`).
- Check `lib/services/app_config.dart` URL matches your emulator/device.
- On Android Emulator, use `10.0.2.2` (not `localhost`) to reach the host PC.
- Ensure your PC's firewall allows port 5000.

**MySQL connection error**
- Verify MySQL is running and the credentials in `server/.env` are correct.
- Run `database/schema.sql` to create the database/tables first.

**CORS error**
- The backend enables CORS for all origins (`CORS_ORIGIN=*`). For production,
  restrict this to your app's domain.
