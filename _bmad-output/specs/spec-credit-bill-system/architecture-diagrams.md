# Architecture Diagrams

## System Architecture Overview

```mermaid
graph TB
    subgraph "Frontend Layer"
        subgraph "Mobile Apps"
            IOS[Mobile App iOS]
            AND[Mobile App Android]
        end
        WEB[Web Dashboard]
    end
    
    subgraph "API Gateway"
        API[REST API Gateway]
    end
    
    subgraph "Core Services"
        AUTH[Authentication Service]
        CREDIT[Credit Service]
        BILLING[Billing Service]
        NOTIFICATION[Notification Service]
        SYNC[Synchronization Service]
    end
    
    subgraph "Data Layer"
        DB[(PostgreSQL Database)]
        CACHE[(Redis Cache)]
        STORAGE[(File Storage)]
    end
    
    subgraph "External Systems"
        POS[POS Integration]
        PAYMENT[Payment Gateways]
        THIRD_PARTY[Third-party Services]
    end
    
    IOS --> API
    AND --> API
    WEB --> API
    API --> AUTH
    API --> CREDIT
    API --> BILLING
    API --> NOTIFICATION
    API --> SYNC
    AUTH --> DB
    CREDIT --> DB
    BILLING --> DB
    NOTIFICATION --> CACHE
    SYNC --> CACHE
    SYNC --> DB
    BILLING --> PAYMENT
    CREDIT --> THIRD_PARTY
```

## Data Flow

1. User authentication through API Gateway
2. Business logic routing to appropriate services
3. Data persistence in PostgreSQL database
4. Caching for frequently accessed data
5. Cross-platform synchronization

## Service Communication

All services communicate via REST APIs with JWT authentication. Synchronous calls for real-time operations, asynchronous for bulk processing.