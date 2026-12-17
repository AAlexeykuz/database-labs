-- 1. Многотабличная выборка (INNER JOIN): товар + категория + продавец
SELECT
    products.id AS product_id,
    products.title AS product_title,
    products.price AS product_price,
    categories.name AS category_name,
    sellers.store_name
FROM
    products
    JOIN categories ON products.category_id = categories.id
    JOIN sellers ON products.seller_id = sellers.user_id;

-- 2. Агрегация (GROUP BY + HAVING): выручка продавцов выше 20 000 000
SELECT products.seller_id AS seller_id, SUM(
        order_items.quantity * order_items.unit_price
    ) AS revenue
FROM order_items
    JOIN products ON order_items.product_id = products.id
GROUP BY
    products.seller_id
HAVING
    SUM(
        order_items.quantity * order_items.unit_price
    ) > 20000000;

-- 3. Подзапрос (EXISTS): пользователи, у которых есть корзина с товарами
SELECT users.full_name, users.email
FROM users
WHERE
    EXISTS (
        SELECT 1
        FROM carts
            JOIN cart_items ON carts.id = cart_items.cart_id
        WHERE
            carts.user_id = users.id
    );

-- 4. CTE (WITH): пользователи с суммой заказов больше 19 000
WITH
    user_spending AS (
        SELECT user_id, SUM(total_amount) AS total_spent
        FROM orders
        GROUP BY
            user_id
    )
SELECT users.full_name, user_spending.total_spent
FROM user_spending
    JOIN users ON user_spending.user_id = users.id
WHERE
    user_spending.total_spent > 19000
ORDER BY user_spending.total_spent DESC;

-- 5. Оконная функция (ROW_NUMBER): топ-3 самых дорогих товара в каждой категории
WITH
    ranked_products AS (
        SELECT categories.name AS category, products.title, products.price, ROW_NUMBER() OVER (
                PARTITION BY
                    products.category_id
                ORDER BY products.price DESC
            ) AS row_number
        FROM products
            JOIN categories ON categories.id = products.category_id
    )
SELECT category, title, price
FROM ranked_products
WHERE
    row_number <= 3;