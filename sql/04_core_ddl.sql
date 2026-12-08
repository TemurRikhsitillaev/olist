DROP SCHEMA IF EXISTS core CASCADE;
CREATE SCHEMA core;

CREATE TABLE core.dim_date(
    date DATE PRIMARY KEY,
    year SMALLINT NOT NULL,
    month SMALLINT NOT NULL,
    iso_day_of_week SMALLINT NOT NULL,
    is_weekend BOOLEAN NOT NULL
);

CREATE TABLE core.dim_geo(
    zip_code_prefix TEXT PRIMARY KEY,
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    state TEXT NOT NULL,
    city TEXT NOT NULL
);

CREATE TABLE core.dim_seller(
    seller_sk BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    seller_id TEXT UNIQUE NOT NULL,
    zip_code_prefix TEXT NOT NULL,
    state TEXT NOT NULL,
    city TEXT NOT NULL
);

CREATE TABLE core.dim_product(
    product_sk BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id TEXT UNIQUE NOT NULL,
    category_name TEXT,
    category_name_en TEXT,
    name_length INTEGER,
    description_length INTEGER,
    photos_qty INTEGER,
    weight_g INTEGER,
    length_cm INTEGER,
    height_cm INTEGER,
    width_cm INTEGER
);

CREATE TABLE core.dim_customer(
    customer_sk BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id TEXT UNIQUE NOT NULL,
    customer_unique_id TEXT NOT NULL,
    zip_code_prefix TEXT NOT NULL,
    state TEXT NOT NULL,
    city TEXT NOT NULL
);

CREATE TABLE core.fct_order(
    order_id TEXT PRIMARY KEY,
    customer_sk BIGINT NOT NULL REFERENCES core.dim_customer(customer_sk),
    status TEXT NOT NULL,
    purchase_at TIMESTAMP NOT NULL,
    approved_at TIMESTAMP,
    delivered_carrier_at TIMESTAMP,
    delivered_customer_at TIMESTAMP,
    estimated_delivery_date DATE NOT NULL
);

CREATE TABLE core.fct_order_item(
    order_id TEXT NOT NULL REFERENCES core.fct_order(order_id),
    order_item_id INTEGER NOT NULL,
    product_sk BIGINT NOT NULL REFERENCES core.dim_product(product_sk),
    seller_sk BIGINT NOT NULL REFERENCES core.dim_seller(seller_sk),
    shipping_limit_date TIMESTAMP NOT NULL,
    price NUMERIC NOT NULL,
    freight_value NUMERIC NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE core.fct_payment(
    order_id TEXT NOT NULL REFERENCES core.fct_order(order_id),
    sequential INTEGER NOT NULL,
    type TEXT NOT NULL,
    installments INTEGER NOT NULL,
    value NUMERIC NOT NULL,
    PRIMARY KEY (order_id, sequential)
);

CREATE TABLE core.fct_review(
    review_id TEXT NOT NULL,
    order_id TEXT NOT NULL REFERENCES core.fct_order(order_id),
    score SMALLINT NOT NULL,
    comment_title TEXT,
    comment_message TEXT,
    creation_date TIMESTAMP NOT NULL,
    answer_timestamp TIMESTAMP NOT NULL,
    PRIMARY KEY (review_id, order_id)
);