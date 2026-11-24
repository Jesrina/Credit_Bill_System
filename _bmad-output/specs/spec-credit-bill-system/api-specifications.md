# API Specifications

## Base URLs
- Production: `https://api.creditbill.com/v1`
- Staging: `https://staging.api.creditbill.com/v1`
- Development: `http://localhost:8080/v1`

## Authentication
All API endpoints require JWT tokens in the Authorization header:
```
Authorization: Bearer <token>
```

## Common Response Format
```json
{
  "success": true,
  "data": {},
  "message": "Optional message",
  "timestamp": "2026-10-20T11:30:00Z"
}
```

## Error Response Format
```json
{
  "success": false,
  "error": {
    "code": "ERROR_CODE",
    "message": "Human readable error message",
    "details": "Additional error details"
  },
  "timestamp": "2026-10-20T11:30:00Z"
}
```

## Endpoints

### Authentication

#### POST /auth/login
**Description:** Authenticate user and return JWT token
**Request Body:**
```json
{
  "email": "string",
  "password": "string",
  "userType": "merchant|customer|admin"
}
```

#### POST /auth/register
**Description:** Register new user
**Request Body:**
```json
{
  "email": "string",
  "password": "string",
  "name": "string",
  "userType": "merchant|customer|admin",
  "merchantId": "optional for customers"
}
```

### Credit Management

#### GET /credits/customer/{customerId}
**Description:** Get customer credit information
**Response:** Customer credit limit, remaining credit, credit score

#### PUT /credits/update-limit
**Description:** Update customer credit limit
**Request Body:**
```json
{
  "customerId": "string",
  "newLimit": "number",
  "reason": "string"
}
```

### Invoicing

#### POST /invoices/generate
**Description:** Generate new invoice
**Request Body:**
```json
{
  "customerId": "string",
  "items": [
    {
      "productId": "string",
      "quantity": "number",
      "unitPrice": "number"
    }
  ],
  "dueDate": "YYYY-MM-DD",
  "paymentTerms": "string"
}
```

#### GET /invoices/{invoiceId}
**Description:** Get invoice details

#### PUT /invoices/{invoiceId}/status
**Description:** Update invoice status
**Request Body:**
```json
{
  "status": "draft|sent|paid|overdue|cancelled"
}
```

### Payments

#### POST /payments/process
**Description:** Process payment for invoice
**Request Body:**
```json
{
  "invoiceId": "string",
  "paymentMethod": "credit_card|bank_transfer|cash|digital_wallet",
  "amount": "number",
  "paymentDetails": "object depending on payment method"
}
```

#### GET /payments/history/{customerId}
**Description:** Get payment history for customer

### Reporting

#### GET /reports/merchant/{merchantId}/credit
**Description:** Credit reports for merchant
**Query Parameters:**
- `startDate`: YYYY-MM-DD
- `endDate`: YYYY-MM-DD
- `customerId`: optional

#### GET /reports/dashboard/{userId}
**Description:** User dashboard with key metrics

### Synchronization

#### POST /sync/data
**Description:** Sync data between platforms
**Request Body:**
```json
{
  "platform": "ios|android|web",
  "data": "object",
  "timestamp": "ISO timestamp"
}
```

#### GET /sync/status/{userId}
**Description:** Get last sync status