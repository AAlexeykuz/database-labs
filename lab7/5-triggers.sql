-- ==========================================
-- 5. ТРАНЗАКЦИИ, ФУНКЦИИ И ТРИГГЕРЫ (PL/pgSQL)
-- ==========================================

-- [Транзакция 1: Успешное выполнение между BEGIN и COMMIT]
-- Создаёт нового пользователя, корзину, проверяет остаток на складе с блокировкой строки (FOR UPDATE) и добавляет товар в корзину.
BEGIN;

INSERT INTO
    users (full_name, email)
VALUES ('pon pon', 'email4@gmail.com');

INSERT INTO
    carts (user_id)
SELECT id
FROM users
WHERE
    email = 'email4@gmail.com';

DO $$
BEGIN
    IF COALESCE((SELECT quantity FROM stock WHERE product_id = 2 FOR UPDATE), 0) < 5 THEN
        RAISE EXCEPTION 'Недостаточно товара на складе (id=1)';
    END IF;
END;
$$;

INSERT INTO
    cart_items (cart_id, product_id, quantity)
SELECT c.id, 1, 5
FROM carts c
    JOIN users u ON u.id = c.user_id
WHERE
    u.email = 'email4@gmail.com';

COMMIT;

-- [Транзакция 2: Откат изменений через ROLLBACK при ошибке]
-- Демонстрирует, что при сбое или явном ROLLBACK частичные изменения (например, создание пользователя и корзины) не сохраняются.
BEGIN;

INSERT INTO
    users (full_name, email)
VALUES (
        'Тест Отката',
        'rollback_test@gmail.com'
    );

INSERT INTO
    carts (user_id)
SELECT id
FROM users
WHERE
    email = 'rollback_test@gmail.com';

-- Намеренная ошибка (например, запрос несуществующего товара с жёсткой проверкой)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM stock WHERE product_id = -999) THEN
        RAISE EXCEPTION 'Намеренная ошибка для проверки отката транзакции';
    END IF;
END;
$$;

ROLLBACK;

-- Проверка, что пользователь из отклонённой транзакции не попал в таблицу users.
SELECT id, full_name, email
FROM users
WHERE
    email = 'rollback_test@gmail.com';

-- [Функция 1: Атомарное оформление заказа из корзины place_order]
-- Создаёт заказ, переносит позиции из cart_items в order_items, проверяет остаток, списывает его со stock и очищает корзину.
-- При нехватке товара возбуждает исключение и откатывает изменения функции.
CREATE OR REPLACE FUNCTION place_order(p_cart_id BIGINT)
RETURNS BIGINT AS $$
DECLARE
    v_user_id INTEGER;
    v_order_id BIGINT;
    v_order_price NUMERIC(12, 2) := 0;
    v_product_price NUMERIC(12, 2) := 0;
    v_stock_qty INTEGER := 0;
    item RECORD;
BEGIN
    SELECT user_id
    INTO v_user_id
    FROM carts
    WHERE id = p_cart_id;

    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Корзина с id=% не найдена', p_cart_id;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM cart_items WHERE cart_id = p_cart_id) THEN
        RAISE EXCEPTION 'Корзина с id=% пуста', p_cart_id;
    END IF;

    INSERT INTO orders (user_id, status, total_amount)
    VALUES (v_user_id, 'Оформлен', 1)
    RETURNING id INTO v_order_id;

    FOR item IN (
        SELECT product_id, quantity
        FROM cart_items
        WHERE cart_id = p_cart_id
    ) LOOP
        SELECT quantity
        INTO v_stock_qty
        FROM stock
        WHERE product_id = item.product_id
        FOR UPDATE;

        IF COALESCE(v_stock_qty, 0) < item.quantity THEN
            RAISE EXCEPTION 'Недостаточно товара на складе (id=%, доступно=%, нужно=%)',
                item.product_id, COALESCE(v_stock_qty, 0), item.quantity;
        END IF;

        SELECT price
        INTO v_product_price
        FROM products
        WHERE id = item.product_id;

        INSERT INTO order_items (order_id, product_id, quantity, unit_price)
        VALUES (v_order_id, item.product_id, item.quantity, v_product_price);

        UPDATE stock
        SET quantity = quantity - item.quantity,
            updated_at = now()
        WHERE product_id = item.product_id;

        v_order_price := v_order_price + (item.quantity * v_product_price);
    END LOOP;

    DELETE FROM cart_items WHERE cart_id = p_cart_id;

    UPDATE orders
    SET total_amount = v_order_price
    WHERE id = v_order_id;

    RETURN v_order_id;
END;
$$ LANGUAGE plpgsql;

-- Пример вызова функции place_order (подставьте актуальный id непустой корзины):
-- SELECT place_order(212);

-- [Функция 2: Средний рейтинг товара по отзывам]
-- Вычисляет и возвращает средний балл товара с округлением до двух знаков после запятой.
CREATE OR REPLACE FUNCTION average_rating(p_product_id BIGINT)
RETURNS DECIMAL AS $$
DECLARE
    v_average_rating DECIMAL(3, 2);
BEGIN
    SELECT ROUND(AVG(reviews.score), 2)
    INTO v_average_rating
    FROM reviews
    WHERE reviews.product_id = p_product_id;

    RETURN v_average_rating;
END;
$$ LANGUAGE plpgsql;

-- Пример вызова функции среднего рейтинга:
SELECT average_rating (1);

-- [Функция 3: Выручка продавца за указанный период]
-- Считает суммарную выручку продавца по позициям заказов за заданный интервал времени.
CREATE OR REPLACE FUNCTION seller_revenue_for_period(
    p_seller_id INTEGER,
    p_from TIMESTAMPTZ,
    p_to TIMESTAMPTZ
)
RETURNS NUMERIC(12, 2) AS $$
DECLARE
    v_revenue NUMERIC(12, 2);
BEGIN
    SELECT COALESCE(SUM(oi.quantity * oi.unit_price), 0)
    INTO v_revenue
    FROM order_items oi
    JOIN products p ON p.id = oi.product_id
    JOIN orders o ON o.id = oi.order_id
    WHERE p.seller_id = p_seller_id
      AND o.created_at >= p_from
      AND o.created_at <= p_to;

    RETURN v_revenue;
END;
$$ LANGUAGE plpgsql;

-- Пример вызова функции выручки продавца за последние 30 дней:
SELECT seller_revenue_for_period (
        (
            SELECT user_id
            FROM sellers
            LIMIT 1
        ), now() - INTERVAL '30 days', now()
    );

-- [Триггер 1: Аудит изменения цены товара]
-- При обновлении цены в таблице products записывает старую и новую цену, id товара и время в price_audit.

CREATE OR REPLACE FUNCTION log_price_chance()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.price IS DISTINCT FROM OLD.price THEN
        INSERT INTO price_audit (product_id, old_price, new_price)
        VALUES (NEW.id, OLD.price, NEW.price);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_log_price_chance
AFTER UPDATE ON products
FOR EACH ROW EXECUTE FUNCTION log_price_chance();

-- Проверка триггера аудита цен:
UPDATE products SET price = 2000 WHERE id = 1;

SELECT * FROM price_audit WHERE product_id = 1;

-- [Триггер 2: Поддержка денормализованного среднего рейтинга товара]
-- После вставки нового отзыва в reviews пересчитывает средний рейтинг товара в таблице average_rating.

CREATE OR REPLACE FUNCTION update_average_rating()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO average_rating (product_id, avg_rating)
    VALUES (NEW.product_id, 0)
    ON CONFLICT DO NOTHING;

    UPDATE average_rating
    SET avg_rating = (
        SELECT ROUND(AVG(score), 2)
        FROM reviews
        WHERE product_id = NEW.product_id
    )
    WHERE product_id = NEW.product_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_average_rating
AFTER INSERT ON reviews
FOR EACH ROW EXECUTE FUNCTION update_average_rating();

-- Проверка триггера пересчёта рейтинга:
INSERT INTO reviews (user_id, product_id, score) VALUES (1, 1, 4);

SELECT * FROM average_rating WHERE product_id = 1;