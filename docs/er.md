# ER-диаграмма (Crow's Foot)
Сгенерировать картинку можно на https://mermaid.live/

Результат:

![img.png](img.png)

```mermaid
erDiagram
    APP_USER ||--o{ BOOKING : "создает"
    ROOM ||--o{ BOOKING : "сдается в аренду"
    BOOKING ||--o| PAYMENT : "оплачивается (слабая сущность)"
    BOOKING ||--o{ BOOKING_EVENT : "порождает (слабая сущность)"
    ROOM ||--o{ ROOM_AMENITY : "имеет"
    AMENITY ||--o{ ROOM_AMENITY : "входит в"

    APP_USER {
        bigint user_id PK
        string email UK
        string full_name
        string phone
        string role
        string password_hash
        timestamptz created_at
    }
    ROOM {
        bigint room_id PK
        string code UK
        string name
        int capacity
        decimal hourly_rate
        boolean is_active
        timestamptz created_at
    }
     BOOKING {
        bigint booking_id "PK"
        bigint room_id "FK"
        bigint user_id "FK"
        timestamptz start_time "Начало брони"
        timestamptz end_time "Окончание брони"
        string status "pending | confirmed | cancelled | expired"
        timestamptz created_at
    }
    PAYMENT {
        bigint payment_id PK
        bigint booking_id FK, UK
        decimal amount
        string status
        timestamptz paid_at
        timestamptz created_at
    }
    BOOKING_EVENT {
        bigint event_id PK
        bigint booking_id FK
        string event_type
        jsonb payload
        timestamptz created_at
    }
    AMENITY {
        bigint amenity_id PK
        string name
    }
    ROOM_AMENITY {
        bigint room_id PK, FK
        bigint amenity_id PK, FK
    }