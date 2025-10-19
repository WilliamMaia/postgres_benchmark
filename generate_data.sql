-- Tabelas
CREATE TABLE customers (
    id SERIAL PRIMARY KEY,
    name TEXT,
    email TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE products (
    id SERIAL PRIMARY KEY,
    name TEXT,
    price NUMERIC(10,2),
    category TEXT
);

CREATE TABLE sales (
    id SERIAL PRIMARY KEY,
    customer_id INT REFERENCES customers(id),
    product_id INT REFERENCES products(id),
    quantity INT,
    total NUMERIC(10,2),
    sale_date TIMESTAMP DEFAULT NOW()
);

-- Inserir 1 milhão de clientes
INSERT INTO customers (name, email)
SELECT
    'Customer ' || g,
    'customer' || g || '@example.com'
FROM generate_series(1, 1000000) AS g;

-- Inserir 10 mil produtos
INSERT INTO products (name, price, category)
SELECT
    'Product ' || g,
    random() * 100,
    CASE WHEN g % 5 = 0 THEN 'Electronics'
         WHEN g % 3 = 0 THEN 'Books'
         ELSE 'Home' END
FROM generate_series(1, 10000) AS g;

-- Inserir 5 milhões de vendas
INSERT INTO sales (customer_id, product_id, quantity, total, sale_date)
SELECT
    (random() * 999999)::int + 1,
    (random() * 9999)::int + 1,
    (random() * 5)::int + 1,
    price * quantity,
    NOW() - (random() * interval '365 days')
FROM (
    SELECT
        (random() * 9999)::int + 1 AS product_id,
        (random() * 5)::int + 1 AS quantity,
        (random() * 100)::numeric AS price
    FROM generate_series(1, 5000000)
) sub;
