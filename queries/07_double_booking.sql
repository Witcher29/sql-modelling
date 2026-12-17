-- Практика 5, часть 3: защита от двойной брони.
-- В проекте уже есть EXCLUDE constraint "booking_no_overlap" (см. init.sql / schema.sql).
-- Ниже — функция для подхода 1 и пример использования обоих подходов.

-- ------------------------------------------------------------------
-- Предусловие: в room и app_user должна быть хотя бы одна строка.
-- ------------------------------------------------------------------
INSERT INTO room (code, name, capacity, hourly_rate)
VALUES ('LAB1', 'Lab room', 4, 500)
ON CONFLICT (code) DO NOTHING;

INSERT INTO app_user (email, full_name, password_hash)
VALUES ('lab@example.com', 'Lab User', 'hash')
ON CONFLICT (email) DO NOTHING;

-- ================================================================
-- Подход 1: SELECT ... FOR UPDATE на родительскую строку room
--           + проверка пересечения + INSERT.
-- ================================================================
CREATE OR REPLACE FUNCTION create_booking_locked(
    p_room_id BIGINT,
    p_user_id BIGINT,
    p_start   TIMESTAMPTZ,
    p_end     TIMESTAMPTZ
) RETURNS BIGINT
    LANGUAGE plpgsql AS $$
DECLARE
    v_booking_id BIGINT;
BEGIN
    -- 1. Сериализуем все брони этой комнаты: блокируем строку room.
    --    Второй параллельный вызов будет ждать, пока первый не COMMIT-ит.
    PERFORM 1 FROM room WHERE room_id = p_room_id FOR UPDATE;

    -- 2. Проверка пересечения (под блокировкой — безопасно).
    IF EXISTS (
        SELECT 1 FROM booking
        WHERE room_id = p_room_id
          AND status IN ('pending', 'confirmed')
          AND tstzrange(start_time, end_time) && tstzrange(p_start, p_end)
    ) THEN
        RAISE EXCEPTION 'overlap for room % [%, %)', p_room_id, p_start, p_end
            USING ERRCODE = '23P01';
    END IF;

    -- 3. Вставка.
    INSERT INTO booking (room_id, user_id, start_time, end_time, status)
    VALUES (p_room_id, p_user_id, p_start, p_end, 'pending')
    RETURNING booking_id INTO v_booking_id;

    RETURN v_booking_id;
END;
$$;

-- Пример вызова (в одной сессии):
--   BEGIN;
--   SELECT create_booking_locked(1, 1, now() + interval '1 day',
--                                       now() + interval '1 day 2 hours');
--   COMMIT;
--
-- Параллельно из второй сессии тот же вызов с тем же интервалом ->
--   сессия 2 ЖДЁТ, пока сессия 1 не COMMIT-ит.
--   Потом сессия 2 получает ERROR 23P01 "overlap for room ..." (из RAISE).

-- ================================================================
-- Подход 2: EXCLUDE constraint booking_no_overlap.
-- Просто вставляем — при пересечении БД сама вернёт 23P01.
-- ================================================================
-- Пример (в одной сессии):
--   INSERT INTO booking (room_id, user_id, start_time, end_time, status)
--   VALUES (1, 1, now() + interval '1 day', now() + interval '1 day 2 hours', 'pending');
--
-- Параллельно из второй сессии — тот же INSERT с пересекающимся интервалом:
--   сессия 2 ЖДЁТ (пока сессия 1 не COMMIT) или падает сразу,
--   в зависимости от того, как быстро отработал индекс.
--   После COMMIT сессии 1 сессия 2 получает:
--     ERROR: conflicting key value violates exclusion constraint "booking_no_overlap"
--     SQLSTATE: 23P01