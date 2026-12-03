SELECT
    title,
    attributes ->> 'author' AS author,
    (attributes ->> 'pages')::int AS pages
FROM products
WHERE
    category_id = 2
    AND (attributes ->> 'pages')::int > 900
ORDER BY pages DESC
LIMIT 10;

EXPLAIN (
    ANALYZE
)
SELECT id, title, price
FROM products
WHERE
    attributes @> '{"season": "winter", "size": "S"}'
LIMIT 10;

CREATE INDEX idx_products_attributes_gin ON products USING GIN (attributes);