-- 1. Извлечение текстовых и числовых полей через ->> (и -> для вложенного JSON)
-- Показывает книги с числом страниц больше 900, отсортированные по убыванию страниц.
SELECT
    id,
    title,
    price,
    attributes -> 'author' AS author_json,
    attributes ->> 'author' AS author,
    (attributes ->> 'pages')::int AS pages,
    (attributes ->> 'year')::int AS year
FROM products
WHERE
    attributes ->> 'author' IS NOT NULL
    AND (attributes ->> 'pages')::int > 900
ORDER BY pages DESC
LIMIT 10;

-- 2. Фильтрация по вхождению JSON-фрагмента через оператор @>
-- Находит товары из одежды для зимнего сезона размера S.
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

-- 3. Проверка наличия ключа через оператор ? и выборка характеристик электроники
-- Отбирает товары, у которых задан ключ ram_gb (оператор памяти RAM).
SELECT
    id,
    title,
    price,
    (attributes ->> 'screen_inch')::numeric AS screen_inch,
    (attributes ->> 'ram_gb')::int AS ram_gb
FROM products
WHERE
    attributes ? 'ram_gb'
    AND (attributes ->> 'ram_gb')::int >= 8
ORDER BY ram_gb DESC, price ASC;