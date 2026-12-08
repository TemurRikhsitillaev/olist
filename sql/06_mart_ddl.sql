DROP SCHEMA IF EXISTS mart CASCADE;
CREATE SCHEMA mart;

CREATE TABLE mart.delivery_sla(
    order_id TEXT PRIMARY KEY,
    purchase_at TIMESTAMP NOT NULL,
    approved_at TIMESTAMP NOT NULL,
    delivered_carrier_at TIMESTAMP NOT NULL,
    delivered_customer_at TIMESTAMP NOT NULL,
    estimated_delivery_date DATE NOT NULL,
    payment_days INTEGER NOT NULL,
    handling_days INTEGER NOT NULL,
    transit_days INTEGER NOT NULL,
    delivery_days INTEGER NOT NULL,
    estimated_days INTEGER NOT NULL,
    deviation_days INTEGER NOT NULL,
    is_late BOOLEAN NOT NULL,
    customer_state TEXT NOT NULL,
    purchase_year INTEGER NOT NULL,
    purchase_month INTEGER NOT NULL,
    items_count INTEGER NOT NULL,
    sellers_count INTEGER NOT NULL,
    categories_count INTEGER NOT NULL
);