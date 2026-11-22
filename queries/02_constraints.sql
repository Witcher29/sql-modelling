-- Очистка таблиц перед тестами
TRUNCATE booking_event, payment, booking, room_amenity, amenity, room, app_user RESTART IDENTITY CASCADE;

-- ==========================================
-- 1. ТЕСТ: Суррогатный PK, UNIQUE (Альтернативный ключ) и DEFAULT
-- ==========================================
-- Позитивный: успешная вставка.
-- Мы не передаем role, значит сработает DEFAULT 'client'.
INSERT INTO app_user (email, full_name, password_hash)
VALUES ('boss@corp.ru', 'Иван Босс', 'hash123');

SELECT user_id, email, role FROM app_user;
-- Ожидается: role = 'client'

-- Негативный (Ожидается ошибка UNIQUE): дубликат email
INSERT INTO app_user (email, full_name, password_hash)
VALUES ('boss@corp.ru', 'Другой Иван', 'hash456');
-- ОЖИДАЕМАЯ ОШИБКА: duplicate key value violates unique constraint "app_user_email_key"

-- Негативный (Ожидается ошибка NOT NULL): не передан обязательный full_name
INSERT INTO app_user (email, password_hash)
VALUES ('no_name@corp.ru', 'hash');
-- ОЖИДАЕМАЯ ОШИБКА: null value in column "full_name" of relation "app_user" violates not-null constraint

-- ==========================================
-- 2. ТЕСТ: CHECK (Вместимость комнаты)
-- ==========================================
-- Позитивный: вместимость > 0
INSERT INTO room (code, name, capacity, hourly_rate)
VALUES ('A101', 'Переговорка "Альфа"', 5, 500);

-- Негативный (Ожидается ошибка CHECK): отрицательная вместимость
INSERT INTO room (code, name, capacity)
VALUES ('B202', 'Сломанная', -3);
-- ОЖИДАЕМАЯ ОШИБКА: new row for relation "room" violates check constraint "room_capacity_check"

-- ==========================================
-- 3. ТЕСТ: M:N Связь и Составной первичный ключ
-- ==========================================
-- Позитивный
INSERT INTO amenity (name) VALUES ('Проектор'), ('Маркерная доска');
INSERT INTO room_amenity (room_id, amenity_id) VALUES (1, 1), (1, 2);

-- Негативный (Ожидается ошибка составного PK): дублирование связи
INSERT INTO room_amenity (room_id, amenity_id) VALUES (1, 1);
-- ОЖИДАЕМАЯ ОШИБКА: duplicate key value violates unique constraint "room_amenity_pkey"

-- ==========================================
-- 4. ТЕСТ: CHECK (Время брони) и EXCLUSION (Пересечение)
-- ==========================================
-- Позитивный: создаем корректную бронь (с 10:00 до 12:00)
INSERT INTO booking (room_id, user_id, start_time, end_time, status)
VALUES (1, 1, '2026-12-01 10:00:00+00', '2026-12-01 12:00:00+00', 'confirmed');

-- Негативный (Ожидается ошибка CHECK): конец раньше начала
INSERT INTO booking (room_id, user_id, start_time, end_time, status)
VALUES (1, 1, '2026-12-01 15:00:00+00', '2026-12-01 14:00:00+00', 'pending');
-- ОЖИДАЕМАЯ ОШИБКА: new row for relation "booking" violates check constraint "booking_time_order"

-- Негативный (Ожидается ошибка CHECK): длительность больше 12 часов
INSERT INTO booking (room_id, user_id, start_time, end_time, status)
VALUES (1, 1, '2026-12-02 08:00:00+00', '2026-12-02 21:00:00+00', 'pending');
-- ОЖИДАЕМАЯ ОШИБКА: violates check constraint "booking_max_duration"

-- Негативный (Ожидается ошибка EXCLUSION): пересекаемся по времени с бронью из позитивного теста
INSERT INTO booking (room_id, user_id, start_time, end_time, status)
VALUES (1, 1, '2026-12-01 11:00:00+00', '2026-12-01 13:00:00+00', 'pending');
-- ОЖИДАЕМАЯ ОШИБКА: conflicting key value violates exclusion constraint "booking_no_overlap"

-- ==========================================
-- 5. ТЕСТ: FOREIGN KEY ON DELETE RESTRICT
-- ==========================================
-- У нас уже есть комната (room_id=1), на которую есть бронь.
-- Негативный (Ожидается ошибка FK RESTRICT): пытаемся удалить комнату с бронью
DELETE FROM room WHERE room_id = 1;
-- ОЖИДАЕМАЯ ОШИБКА: update or delete on table "room" violates foreign key constraint "booking_room_id_fkey" on table "booking"

-- ==========================================
-- 6. ТЕСТ: Слабая сущность и ON DELETE CASCADE
-- ==========================================
-- Позитивный: создаем платеж для нашей брони
INSERT INTO payment (booking_id, amount, status)
VALUES (1, 5000, 'paid');

SELECT count(*) AS payments_before FROM payment;
-- Ожидается: 1

-- Проверка каскада: удаляем бронь (booking_id = 1)
DELETE FROM booking WHERE booking_id = 1;

SELECT count(*) AS payments_after FROM payment;
-- Ожидается: 0 (запись удалилась каскадно, так как payment - слабая сущность)