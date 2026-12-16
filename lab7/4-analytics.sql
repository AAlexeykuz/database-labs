-- ==========================================
-- 4. АНАЛИТИЧЕСКИЕ ПРЕДСТАВЛЕНИЯ (VIEW)
-- ==========================================

-- [Отчёт 1: Витрина активных товаров каталога]
-- Объединяет активные товары с категориями и магазинами продавцов, чтобы скрыть JOIN-логику при выборках витрины.
CREATE VIEW v_active_products AS
SELECT products.id, products.title, products.price, categories.name AS category_name, sellers.store_name
FROM
    products
    JOIN categories ON products.category_id = categories.id
    JOIN sellers ON products.seller_id = sellers.user_id
WHERE
    products.is_active = TRUE;

-- Проверка витрины активных товаров с фильтрацией по цене и сортировкой.
SELECT
    title,
    price,
    category_name,
    store_name
FROM v_active_products
WHERE
    price < 5000
ORDER BY price ASC;

-- [Отчёт 2: Эффективность продавцов]
-- Сводит по каждому магазину число уникальных заказов с его товарами и общую выручку по позициям заказов.
CREATE VIEW v_seller_performance AS
SELECT
    sellers.user_id,
    sellers.store_name,
    COUNT(DISTINCT order_items.order_id) AS total_orders_count,
    SUM(
        order_items.quantity * order_items.unit_price
    ) AS total_revenue
FROM
    sellers
    JOIN products ON sellers.user_id = products.seller_id
    JOIN order_items ON products.id = order_items.product_id
GROUP BY
    sellers.user_id,
    sellers.store_name;

-- Проверка отчёта по продавцам с сортировкой по убыванию выручки.
SELECT
    store_name,
    total_orders_count,
    total_revenue
FROM v_seller_performance
ORDER BY total_revenue DESC;

-- [Отчёт 3: Сводка продаж и среднего чека по категориям]
-- Показывает количество товаров, проданные штуки, выручку и средний чек по каждой категории.
CREATE VIEW v_category_sales_summary AS
SELECT
    categories.id AS category_id,
    categories.name AS category_name,
    COUNT(DISTINCT products.id) AS products_count,
    COALESCE(SUM(order_items.quantity), 0) AS units_sold,
    COALESCE(
        SUM(
            order_items.quantity * order_items.unit_price
        ),
        0
    ) AS total_revenue,
    ROUND(
        COALESCE(
            AVG(order_items.unit_price),
            0
        ),
        2
    ) AS avg_unit_price
FROM
    categories
    LEFT JOIN products ON products.category_id = categories.id
    LEFT JOIN order_items ON order_items.product_id = products.id
GROUP BY
    categories.id,
    categories.name;

-- Проверка сводки по категориям.
SELECT
    category_name,
    products_count,
    units_sold,
    total_revenue,
    avg_unit_price
FROM v_category_sales_summary
ORDER BY total_revenue DESC;

-- [Отчёт 4: Активность и LTV покупателей]
-- Агрегирует по пользователям количество заказов, общую сумму покупок и дату последнего заказа.
CREATE VIEW v_customer_order_stats AS
SELECT
    users.id AS user_id,
    users.full_name,
    users.email,
    COUNT(orders.id) AS orders_count,
    COALESCE(SUM(orders.total_amount), 0) AS total_spent,
    MAX(orders.created_at) AS last_order_at
FROM users
    LEFT JOIN orders ON orders.user_id = users.id
GROUP BY
    users.id,
    users.full_name,
    users.email;

-- Проверка отчёта по покупателям с наибольшими тратами.
SELECT
    full_name,
    email,
    orders_count,
    total_spent,
    last_order_at
FROM v_customer_order_stats
WHERE
    orders_count > 0
ORDER BY total_spent DESC
LIMIT 20;

-- [Материализованный отчёт: Дневная динамика оплат с нарастающим итогом]
-- Физически сохраняет агрегированный дневной отчёт для быстрого чтения аналитикой; обновляется через REFRESH.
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

-- Пример обновления материализованного представления и чтения из него.
REFRESH MATERIALIZED VIEW mv_daily_payments_report;

SELECT
    payment_date,
    payments_count,
    day_amount,
    running_total
FROM mv_daily_payments_report
ORDER BY payment_date DESC;