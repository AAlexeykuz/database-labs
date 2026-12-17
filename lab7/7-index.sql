-- фильтрация JSONB через @> из пункта 6
EXPLAIN (
    ANALYZE,
    BUFFERS
)
SELECT
    id,
    title,
    price,
    attributes ->> 'size' AS size,
    attributes ->> 'season' AS season
FROM products
WHERE
    attributes @> '{"season": "winter", "size": "S"}'
ORDER BY price ASC;

-- GIN-индекс для поиска вхождения по JSONB-полю attributes
CREATE INDEX idx_products_attributes_gin ON products USING GIN (attributes);

-- многотабличная выборка из пункта 3 с фильтром по продавцу и цене
EXPLAIN (
    ANALYZE,
    BUFFERS
)
SELECT
    products.id AS product_id,
    products.title AS product_title,
    products.price AS product_price,
    categories.name AS category_name,
    sellers.store_name
FROM
    products
    JOIN categories ON products.category_id = categories.id
    JOIN sellers ON products.seller_id = sellers.user_id
WHERE
    products.seller_id = (
        SELECT user_id
        FROM sellers
        LIMIT 1
    )
    AND products.price > 5000;

CREATE INDEX idx_products_seller_price ON products (seller_id, price);