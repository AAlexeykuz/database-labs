-- [Базовая выборка + DISTINCT + псевдонимы]
-- Выводит уникальные пары наименований и цен товаров с читаемыми заголовками столбцов.
SELECT DISTINCT
    title AS product_title,
    price AS product_price
FROM products;

-- [Фильтрация с AND / OR и скобками]
-- Отбирает активные товары, которые либо дешевле 3000, либо относятся к категории с id = 1.
SELECT id, title, price, is_active
FROM products
WHERE
    is_active = TRUE
    AND (
        price < 3000
        OR category_id = 1
    );

-- [Предикаты BETWEEN, IN, LIKE и IS NULL + COALESCE]
-- Ищет товары в ценовом диапазоне 1000..5000 по категориям 1 и 2 с шаблоном названия и без описания, подставляя заглушку для NULL.
SELECT
    id,
    title,
    COALESCE(
        description,
        'Описание отсутствует'
    ) AS description_text,
    price
FROM products
WHERE
    price BETWEEN 1000 AND 5000
    AND category_id IN (1, 2)
    AND title LIKE 'Товар №11%'
    AND description IS NULL;

-- [Сортировка по двум столбцам в разных направлениях]
-- Сортирует товары сначала по убыванию цены, а при равной цене — по возрастанию даты создания.
SELECT id, title, price, created_at
FROM products
ORDER BY price DESC, created_at ASC;

-- [Пагинация через LIMIT и OFFSET]
-- Возвращает третью страницу товаров по 10 записей на странице (пропуская первые 20 строк).
SELECT id, title, price
FROM products
ORDER BY id
LIMIT 10
OFFSET
    20;

-- [Многотабличное внутреннее соединение (INNER JOIN)]
-- Объединяет товары с их категориями и магазинами-продавцами для вывода каталожной карточки.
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

-- [Левое внешнее соединение (LEFT JOIN)]
-- Выводит все товары и идентификаторы связанных отзывов, сохраняя товары без отзывов (с NULL).
SELECT products.title, reviews.id AS review_id
FROM products
    LEFT JOIN reviews ON products.id = reviews.product_id;

-- [Агрегация с GROUP BY и фильтрация групп через HAVING]
-- Считает количество товаров и среднюю цену по каждой категории среди категорий с более чем 500 товарами.
SELECT
    categories.name AS category_name,
    COUNT(products.id) AS products_count,
    ROUND(AVG(products.price), 2) AS avg_price
FROM products
    JOIN categories ON products.category_id = categories.id
GROUP BY
    categories.id,
    categories.name
HAVING
    COUNT(products.id) > 500
ORDER BY products_count DESC;

-- [Фильтрация выручки продавцов через GROUP BY и HAVING]
-- Находит продавцов, суммарная выручка которых по позициям заказов превышает 20 000 000.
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
    ) > 20000000
ORDER BY revenue DESC;

-- [Скалярный подзапрос]
-- Выбирает товары, цена которых выше средней цены по всему каталогу.
SELECT title, price
FROM products
WHERE
    price > (
        SELECT AVG(price)
        FROM products
    );

-- [Подзапрос с оператором IN]
-- Находит пользователей, у которых оформлен хотя бы один заказ.
SELECT full_name, email
FROM users
WHERE
    id IN (
        SELECT user_id
        FROM orders
    );

-- [Коррелированный подзапрос с EXISTS]
-- Выводит пользователей, у которых существует корзина с добавленными товарами.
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

-- [Обычное CTE (WITH)]
-- Сначала агрегирует сумму заказов по каждому пользователю, затем отбирает покупателей с тратами свыше 19 000.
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

-- [Рекурсивное CTE (WITH RECURSIVE)]
-- Обходит иерархию категорий от корневых узлов вниз с вычислением уровня вложенности (depth).
WITH RECURSIVE
    category_tree AS (
        SELECT id, parent_id, name, 1 AS depth
        FROM categories
        WHERE
            parent_id IS NULL
        UNION ALL
        SELECT categories.id, categories.parent_id, categories.name, category_tree.depth + 1
        FROM categories
            JOIN category_tree ON categories.parent_id = category_tree.id
    )
SELECT id, parent_id, name, depth
FROM category_tree
ORDER BY depth, id;

-- [Ранжирующие оконные функции: ROW_NUMBER, RANK, DENSE_RANK]
-- Строит рейтинг товаров по цене внутри каждой категории, показывая разницу в нумерации при одинаковых ценах.
SELECT
    categories.name AS category_name,
    products.title,
    products.price,
    ROW_NUMBER() OVER w AS row_num,
    RANK() OVER w AS rank_num,
    DENSE_RANK() OVER w AS dense_rank_num
FROM products
    JOIN categories ON categories.id = products.category_id
WINDOW w AS (
        PARTITION BY
            products.category_id
        ORDER BY products.price DESC
    );

-- [Топ-3 в группе через оконную функцию ROW_NUMBER и CTE]
-- Нумерует товары внутри категории по убыванию цены и оставляет по три самых дорогих товара на категорию.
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
    row_number <= 3
ORDER BY category, row_number;

-- [Оконная агрегация (нарастающий итог) и функции смещения LAG / LEAD]
-- Считает дневную сумму оплат, накопительный итог по датам и разницу со следующим и предыдущим днём.
SELECT
    paid_at::date AS payment_date,
    SUM(amount) AS day_amount,
    SUM(SUM(amount)) OVER (
        ORDER BY paid_at::date ASC
    ) AS running_total,
    LEAD(SUM(amount)) OVER (
        ORDER BY paid_at::date ASC
    ) - SUM(amount) AS next_day_difference,
    SUM(amount) - LAG(SUM(amount)) OVER (
        ORDER BY paid_at::date ASC
    ) AS previous_day_difference
FROM payments
GROUP BY
    payment_date
ORDER BY payment_date;

-- [Доля выручки продавца в категории через оконную функцию SUM OVER PARTITION BY]
-- Вычисляет долю каждого продавца в общей выручке соответствующей категории без потери строк детализации.
SELECT sellers.store_name, products.category_id, SUM(
        order_items.unit_price * order_items.quantity
    ) / SUM(
        SUM(
            order_items.unit_price * order_items.quantity
        )
    ) OVER (
        PARTITION BY
            products.category_id
    ) AS revenue_percentage
FROM
    sellers
    JOIN products ON products.seller_id = sellers.user_id
    JOIN order_items ON order_items.product_id = products.id
GROUP BY
    sellers.store_name,
    products.category_id
ORDER BY sellers.store_name, products.category_id;