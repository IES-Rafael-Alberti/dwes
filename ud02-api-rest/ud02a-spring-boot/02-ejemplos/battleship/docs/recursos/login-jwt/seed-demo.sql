-- Optional fixture for a fresh, disposable H2 database after Flyway V6.
-- Do not run on the PostgreSQL instance or add this file to db/migration.
INSERT INTO game (status, board_size, created_at, active, cancelled_at) VALUES
    ('PENDING', 8, TIMESTAMP '2026-01-15 10:00:00', TRUE, NULL),
    ('IN_PROGRESS', 10, TIMESTAMP '2026-01-15 10:05:00', TRUE, NULL),
    ('WON', 10, TIMESTAMP '2026-01-15 10:10:00', TRUE, NULL),
    ('CANCELLED', 12, TIMESTAMP '2026-01-15 10:15:00', FALSE, TIMESTAMP '2026-01-15 10:20:00');

INSERT INTO ship (game_id, ship_name, length, start_x, start_y, is_horizontal, sunk)
SELECT id, 'Patrol', 2, 1, 1, TRUE, FALSE
FROM game WHERE created_at = TIMESTAMP '2026-01-15 10:05:00';

INSERT INTO ship (game_id, ship_name, length, start_x, start_y, is_horizontal, sunk)
SELECT id, 'Scout', 2, 3, 3, TRUE, TRUE
FROM game WHERE created_at = TIMESTAMP '2026-01-15 10:10:00';

INSERT INTO attack (game_id, x, y, hit, created_at)
SELECT id, 1, 1, TRUE, TIMESTAMP '2026-01-15 10:06:00'
FROM game WHERE created_at = TIMESTAMP '2026-01-15 10:05:00';

INSERT INTO attack (game_id, x, y, hit, created_at)
SELECT id, 0, 0, FALSE, TIMESTAMP '2026-01-15 10:07:00'
FROM game WHERE created_at = TIMESTAMP '2026-01-15 10:05:00';

INSERT INTO attack (game_id, x, y, hit, created_at)
SELECT id, 3, 3, TRUE, TIMESTAMP '2026-01-15 10:11:00'
FROM game WHERE created_at = TIMESTAMP '2026-01-15 10:10:00';

INSERT INTO attack (game_id, x, y, hit, created_at)
SELECT id, 4, 3, TRUE, TIMESTAMP '2026-01-15 10:12:00'
FROM game WHERE created_at = TIMESTAMP '2026-01-15 10:10:00';
