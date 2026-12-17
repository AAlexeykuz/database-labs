-- 1. Функция: расчёт среднего рейтинга товара по отзывам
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

SELECT average_rating (1);

-- 2. Триггер для поддержания price_audit при изменении цены товара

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

UPDATE products SET price = 2000 WHERE id = 1;

SELECT * FROM price_audit WHERE product_id = 1;

-- 3. Триггер для поддержания average_rating при добавлении отзыва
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

INSERT INTO reviews (user_id, product_id, score) VALUES (1, 1, 3);

SELECT * FROM average_rating WHERE product_id = 1;