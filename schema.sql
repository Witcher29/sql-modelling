-- Расширение для exclusion constraint по room_id (bigint)
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- ------------------------------------------------------------
-- 1. Пользователи
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app_user (
    -- Суррогатный PK
                                        user_id       BIGSERIAL PRIMARY KEY,

    -- Альтернативный (естественный) ключ
                                        email         TEXT NOT NULL UNIQUE CHECK (position('@' in email) > 1),
    full_name     TEXT NOT NULL,
    phone         TEXT,

    -- DEFAULT
    role          TEXT NOT NULL DEFAULT 'client' CHECK (role IN ('guest', 'client', 'admin', 'manager')),

    password_hash TEXT NOT NULL,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
    );

-- ------------------------------------------------------------
-- 2. Комнаты
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS room (
    -- Суррогатный PK
                                    room_id     BIGSERIAL PRIMARY KEY,

    -- Альтернативный ключ
                                    code        TEXT NOT NULL UNIQUE,
                                    name        TEXT NOT NULL,

    -- CHECK
                                    capacity    INT  NOT NULL CHECK (capacity > 0),
    hourly_rate NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (hourly_rate >= 0),
    is_active   BOOLEAN NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
    );

-- ------------------------------------------------------------
-- 3. Удобства (справочник для M:N)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS amenity (
                                       amenity_id BIGSERIAL PRIMARY KEY,
                                       name       TEXT NOT NULL UNIQUE
);

-- ------------------------------------------------------------
-- 4. Связь M:N (Комнаты - Удобства)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS room_amenity (
                                            room_id    BIGINT NOT NULL,
                                            amenity_id BIGINT NOT NULL,

    -- Составной первичный ключ защищает от дублей
                                            PRIMARY KEY (room_id, amenity_id),

    -- ON DELETE CASCADE: если комнату удаляют, связи с удобствами чистяться автоматически
    CONSTRAINT fk_room_amenity_room FOREIGN KEY (room_id)
    REFERENCES room(room_id) ON DELETE CASCADE,
    CONSTRAINT fk_room_amenity_amenity FOREIGN KEY (amenity_id)
    REFERENCES amenity(amenity_id) ON DELETE CASCADE
    );

-- ------------------------------------------------------------
-- 5. Брони
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS booking (
                                       booking_id BIGSERIAL PRIMARY KEY,

    -- ON DELETE RESTRICT: нельзя удалить комнату, если на нее есть брони (защита истории)
                                       room_id    BIGINT NOT NULL REFERENCES room(room_id) ON DELETE RESTRICT,

    -- ON DELETE RESTRICT: нельзя удалить юзера, у которого есть брони
    user_id    BIGINT NOT NULL REFERENCES app_user(user_id) ON DELETE RESTRICT,

    start_time TIMESTAMPTZ NOT NULL,
    end_time   TIMESTAMPTZ NOT NULL,
    status     TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'cancelled', 'expired')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    -- CHECK
    CONSTRAINT booking_time_order CHECK (end_time > start_time),
    CONSTRAINT booking_max_duration CHECK (end_time - start_time <= interval '12 hours')
    );

-- EXCLUSION CONSTRAINT (запрет пересечения броней в одной комнате)
-- Брони «встык» разрешены, так как используется полуинтервал [)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'booking_no_overlap') THEN
ALTER TABLE booking
    ADD CONSTRAINT booking_no_overlap
    EXCLUDE USING gist (
            room_id WITH =,
            tstzrange(start_time, end_time) WITH &&
          )
          WHERE (status IN ('pending', 'confirmed'));
END IF;
END $$;

-- ------------------------------------------------------------
-- 6. Платежи (Слабая сущность)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS payment (
                                       payment_id BIGSERIAL PRIMARY KEY,

    -- ON DELETE CASCADE: если удаляют бронь (ошибочную), платеж удаляется вместе с ней
                                       booking_id BIGINT NOT NULL UNIQUE REFERENCES booking(booking_id) ON DELETE CASCADE,

    amount     NUMERIC(10, 2) NOT NULL CHECK (amount >= 0),
    status     TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'refunded', 'failed')),
    paid_at    TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
    );

-- ------------------------------------------------------------
-- 7. События (Слабая сущность)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS booking_event (
                                             event_id   BIGSERIAL PRIMARY KEY,

    -- ON DELETE CASCADE: события не существуют без брони
                                             booking_id BIGINT NOT NULL REFERENCES booking(booking_id) ON DELETE CASCADE,

    event_type TEXT NOT NULL,
    payload    JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
    );

COMMENT ON TABLE app_user IS 'Пользователи системы. Суррогатный PK, email - альтернативный ключ.';
COMMENT ON COLUMN room.hourly_rate IS 'Почасовая ставка аренды. Не может быть отрицательной (CHECK).';
COMMENT ON TABLE booking IS 'Бронирования комнат. Содержит exclusion constraint для запрета двойных броней.';
COMMENT ON TABLE payment IS 'Слабая сущность. Платеж не может существовать без брони (ON DELETE CASCADE).';
COMMENT ON TABLE room_amenity IS 'Промежуточная таблица для связи M:N с составным первичным ключом.';
