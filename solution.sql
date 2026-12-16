-- Этап 1. Создание и заполнение БД
CREATE SCHEMA IF NOT EXISTS raw_data;

CREATE TABLE IF NOT EXISTS raw_data.sales (
    id INTEGER PRIMARY KEY,
    auto VARCHAR NOT NULL,
    gasoline_consumption NUMERIC(4, 1) DEFAULT NULL,
    price NUMERIC NOT NULL,
    date DATE NOT NULL,
    person_name VARCHAR NOT NULL,
    phone VARCHAR NOT NULL,
    discount SMALLINT NOT NULL DEFAULT 0,
    brand_origin VARCHAR DEFAULT NULL
);

SELECT COUNT(*) FROM raw_data.sales;

CREATE SCHEMA IF NOT EXISTS car_shop;

CREATE TABLE car_shop.brands (
    id SERIAL PRIMARY KEY,
    brand_name VARCHAR NOT NULL UNIQUE,
    brand_origin VARCHAR
);

CREATE TABLE car_shop.cars (
    id SERIAL PRIMARY KEY,
    brand_id INTEGER NOT NULL REFERENCES car_shop.brands(id),
    model VARCHAR NOT NULL,
    gasoline_consumption NUMERIC(4,1),
    CONSTRAINT cars_brand_id_model_unique
        UNIQUE (brand_id, model)
);

CREATE TABLE car_shop.colors (
    id SERIAL PRIMARY KEY,
    color_name VARCHAR NOT NULL UNIQUE
);

CREATE TABLE car_shop.car_colors (
    car_id INTEGER REFERENCES car_shop.cars(id),
    color_id INTEGER REFERENCES car_shop.colors(id),
    PRIMARY KEY (car_id, color_id)
);

CREATE TABLE car_shop.customers (
    id SERIAL PRIMARY KEY,
    person_name VARCHAR NOT NULL,
    phone VARCHAR NOT NULL UNIQUE
);

CREATE TABLE car_shop.sales (
    id SERIAL PRIMARY KEY,
    car_id INTEGER NOT NULL,
    color_id INTEGER NOT NULL,
    customer_id INTEGER NOT NULL REFERENCES car_shop.customers(id),
    sale_date DATE NOT NULL,
    price NUMERIC NOT NULL,
    discount SMALLINT NOT NULL
        CHECK (discount BETWEEN 0 AND 20),

    FOREIGN KEY (car_id, color_id)
        REFERENCES car_shop.car_colors(car_id, color_id)
);

INSERT INTO car_shop.brands (brand_name, brand_origin)
SELECT DISTINCT
	SPLIT_PART(auto, ' ', 1),
	brand_origin
FROM raw_data.sales;

INSERT INTO car_shop.cars 
	(brand_id, model, gasoline_consumption)
SELECT DISTINCT
	b.id,
	SUBSTR(
		SPLIT_PART(auto, ',', 1), 
		STRPOS(SPLIT_PART(auto, ',', 1), ' ') + 1
	),
	s.gasoline_consumption
FROM raw_data.sales s
JOIN car_shop.brands b
    ON b.brand_name = SPLIT_PART(s.auto, ' ', 1);

INSERT INTO car_shop.colors (color_name)
SELECT DISTINCT
	SPLIT_PART(auto, ', ', -1)
FROM raw_data.sales;
    
INSERT INTO car_shop.car_colors (car_id, color_id)
SELECT DISTINCT
	c.id,
	cl.id
FROM raw_data.sales s
JOIN car_shop.brands b
    ON b.brand_name = SPLIT_PART(s.auto, ' ', 1)
JOIN car_shop.cars c
	ON c.brand_id = b.id
    AND c.model = SUBSTR(
        SPLIT_PART(s.auto, ',', 1),
        STRPOS(SPLIT_PART(s.auto, ',', 1), ' ') + 1
    )
JOIN car_shop.colors cl
    ON cl.color_name = SPLIT_PART(s.auto, ', ', -1);

INSERT INTO car_shop.customers (person_name, phone)
SELECT DISTINCT
	person_name,
	phone
FROM raw_data.sales;

INSERT INTO car_shop.sales 
	(car_id, color_id, customer_id, sale_date, price, discount)
SELECT DISTINCT
	c.id,
	cl.id,
	cs.id,
	s.date,
	s.price,
	s.discount
FROM raw_data.sales s
JOIN car_shop.brands b
    ON b.brand_name = SPLIT_PART(s.auto, ' ', 1)
JOIN car_shop.cars c
	ON c.brand_id = b.id
    AND c.model = SUBSTR(
        SPLIT_PART(s.auto, ',', 1),
        STRPOS(SPLIT_PART(s.auto, ',', 1), ' ') + 1
    )
JOIN car_shop.colors cl
    ON cl.color_name = SPLIT_PART(s.auto, ', ', -1)
JOIN car_shop.customers cs
    ON cs.phone = s.phone;


-- Этап 2. Создание выборок

---- Задание 1. Напишите запрос, который выведет процент моделей машин, у которых нет параметра `gasoline_consumption`.

SELECT 
	SUM(CASE
		WHEN gasoline_consumption IS NULL THEN 1
		ELSE 0
	END) * 100.0 / COUNT(*) AS nulls_percentage_gasoline_consumption
FROM car_shop.cars;

---- Задание 2. Напишите запрос, который покажет название бренда и среднюю цену его автомобилей в разбивке по всем годам с учётом скидки.

SELECT 
	b.brand_name,
	EXTRACT(year FROM s.sale_date) AS year,
	ROUND(AVG(s.price*(1 - s.discount/100.0)), 2) AS price_avg
FROM car_shop.sales s
JOIN car_shop.car_colors cc
    ON cc.car_id = s.car_id
    AND cc.color_id = s.color_id
JOIN car_shop.CARS C ON cc.car_id = c.id
JOIN car_shop.BRANDS B ON c.brand_id = b.id
GROUP BY b.brand_name, EXTRACT(year FROM s.sale_date)
ORDER BY b.brand_name, EXTRACT(year FROM s.sale_date);

---- Задание 3. Посчитайте среднюю цену всех автомобилей с разбивкой по месяцам в 2022 году с учётом скидки.

SELECT 
	EXTRACT(MONTH FROM sale_date) AS month,
	EXTRACT(year FROM sale_date) AS year,
	ROUND(AVG(price*(1 - discount/100.0)), 2) AS price_avg
FROM car_shop.sales
WHERE EXTRACT(year FROM sale_date) = 2022
GROUP BY EXTRACT(MONTH FROM sale_date), EXTRACT(year FROM sale_date)
ORDER BY EXTRACT(year FROM sale_date), EXTRACT(MONTH FROM sale_date);

---- Задание 4. Напишите запрос, который выведет список купленных машин у каждого пользователя.

SELECT 
	cs.person_name AS person,
	STRING_AGG((b.brand_name || ' ' || c.model), ', ')
FROM car_shop.sales s
JOIN car_shop.car_colors cc
    ON cc.car_id = s.car_id
    AND cc.color_id = s.color_id
JOIN car_shop.CARS C ON cc.car_id = c.id
JOIN car_shop.BRANDS B ON c.brand_id = b.id
JOIN car_shop.CUSTOMERS CS ON s.customer_id = cs.id
GROUP BY cs.person_name
ORDER BY cs.person_name ASC;

---- Задание 5. Напишите запрос, который вернёт самую большую и самую маленькую цену.

SELECT 
	b.brand_origin,
	MAX(s.price/(1 - s.discount/100.0)) AS price_max,
	MIN(s.price/(1 - s.discount/100.0)) AS price_min
FROM car_shop.sales s
JOIN car_shop.car_colors cc
    ON cc.car_id = s.car_id
    AND cc.color_id = s.color_id
JOIN car_shop.CARS C ON cc.car_id = c.id
JOIN car_shop.BRANDS B ON c.brand_id = b.id
GROUP BY b.brand_origin;

---- Задание 6. Напишите запрос, который покажет количество всех пользователей из США.

SELECT
	COUNT(phone)
FROM car_shop.customers
WHERE phone LIKE '+1%';