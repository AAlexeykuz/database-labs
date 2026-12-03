EXPLAIN (
    ANALYZE
)
WITH
    ranked_products AS (
        SELECT categories.name AS category, title, price, ROW_NUMBER() OVER w
        FROM products
            JOIN categories ON (categories.id = category_id)
        WINDOW w AS (
                PARTITION BY
                    category_id
                ORDER BY price DESC
            )
    )
SELECT category, title, price
FROM ranked_products
WHERE
    row_number <= 3;

CREATE INDEX idx_products_cat_price_desc ON products (category_id, price DESC) INCLUDE (title);

EXPLAIN (
    ANALYZE
)
SELECT id, title, description, price
FROM products
WHERE
    price BETWEEN 1000 AND 5000
    AND category_id IN (1, 2)
    AND title LIKE 'Товар №11%'
    AND description IS NULL;

CREATE INDEX idx_products_title_pattern ON products (title varchar_pattern_ops);

EXPLAIN ( ANALYZE ) UPDATE products SET title = '1';