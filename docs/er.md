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
    }
    ROOM {
        bigint room_id PK
        string code UK
        int capacity
    }
    BOOKING {
        bigint booking_id PK
        bigint room_id FK
        bigint user_id FK
        timestamptz start_time "Начало брони"
        timestamptz end_time "Окончание брони"
        string status "pending | confirmed | cancelled | expired"
        timestamptz created_at
    }
    PAYMENT {
        bigint payment_id "PK"
        bigint booking_id "FK, Слабая сущность"
        decimal amount
    }
    BOOKING_EVENT {
        bigint event_id "PK"
        bigint booking_id "FK, Слабая сущность"
    }
    AMENITY {
        bigint amenity_id PK
        string name
    }
    ROOM_AMENITY {
        bigint room_id PK, FK
        bigint amenity_id PK, FK
    }