-- 1. Нематериализованное представление (VIEW): витрина активных товаров каталога
CREATE VIEW v_active_products AS
SELECT products.id, products.title, products.price, categories.name AS category_name, sellers.store_name
FROM
    products
    JOIN categories ON products.category_id = categories.id
    JOIN sellers ON products.seller_id = sellers.user_id
WHERE
    products.is_active = TRUE;

SELECT
    title,
    price,
    category_name,
    store_name
FROM v_active_products
WHERE
    price < 5000
ORDER BY price ASC;

-- 2. Материализованное представление (MATERIALIZED VIEW): дневная динамика оплат с нарастающим итогом
CREATE MATERIALIZED VIEW mv_daily_payments_report AS
SELECT
    paid_at::date AS payment_date,
    COUNT(*) AS payments_count,
    SUM(amount) AS day_amount,
    SUM(SUM(amount)) OVER (
        ORDER BY paid_at::date ASC
    ) AS running_total
FROM payments
GROUP BY
    paid_at::date
ORDER BY payment_date;

REFRESH MATERIALIZED VIEW mv_daily_payments_report;

SELECT
    payment_date,
    payments_count,
    day_amount,
    running_total
FROM mv_daily_payments_report
ORDER BY payment_date DESC;