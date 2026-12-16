-- [Запрос 1]
EXPLAIN (
    ANALYZE,
    BUFFERS
)
SELECT id, title, price
FROM products
WHERE
    attributes @> '{"season": "winter", "size": "S"}';

-- Создание GIN-индекса для поиска вхождения по JSONB-полю attributes
CREATE INDEX idx_products_attributes_gin ON products USING GIN (attributes);

-- [Запрос 2]
EXPLAIN (
    ANALYZE,
    BUFFERS
)
SELECT id, title, price
FROM products
WHERE
    category_id = 1
    AND price BETWEEN 1000 AND 3000
ORDER BY price DESC;

-- Создание составного B-tree индекса под категорию и цену
CREATE INDEX idx_products_category_price ON products (category_id, price DESC);