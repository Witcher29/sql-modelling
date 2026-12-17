-- Практика 5: подготовка "лабораторных" таблиц для воспроизведения аномалий.

DROP TABLE IF EXISTS lab_counter, lab_booking CASCADE;

-- Счётчик для non-repeatable read / lost update / deadlock
CREATE TABLE lab_counter (
                             id    INT PRIMARY KEY,
                             value INT NOT NULL
);
INSERT INTO lab_counter (id, value) VALUES (1, 100), (2, 200);

-- Мини-журнал броней для phantom read
CREATE TABLE lab_booking (
                             id         SERIAL PRIMARY KEY,
                             room_id    INT NOT NULL,
                             start_time TIMESTAMPTZ NOT NULL,
                             end_time   TIMESTAMPTZ NOT NULL
);

SELECT 'lab tables ready' AS status;
SELECT * FROM lab_counter ORDER BY id;