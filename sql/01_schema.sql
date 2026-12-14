CREATE SCHEMA IF NOT EXISTS retail;

CREATE TABLE IF NOT EXISTS retail.raw_sales (
    source_record bigint PRIMARY KEY,
    row_id text, order_id text, order_date text, product_id text,
    product_name text, category text, subcategory text, region text,
    state text, segment text, sales text, profit text, quantity text,
    discount text, shape_error text
);

CREATE TABLE IF NOT EXISTS retail.rejected_sales (
    source_record bigint PRIMARY KEY REFERENCES retail.raw_sales,
    reasons text[] NOT NULL
);

CREATE TABLE IF NOT EXISTS retail.dim_date (
    order_date date PRIMARY KEY,
    year_month text NOT NULL,
    month_sort integer NOT NULL
);

CREATE TABLE IF NOT EXISTS retail.dim_product (
    product_key integer PRIMARY KEY,
    product_id text NOT NULL,
    product_name text NOT NULL,
    category text NOT NULL,
    subcategory text NOT NULL,
    UNIQUE (product_id, product_name, category, subcategory)
);

CREATE TABLE IF NOT EXISTS retail.dim_region (
    region_key integer PRIMARY KEY,
    region text NOT NULL,
    state text NOT NULL,
    UNIQUE (region, state)
);

CREATE TABLE IF NOT EXISTS retail.fact_sales (
    row_id bigint PRIMARY KEY,
    order_id text NOT NULL,
    order_date date NOT NULL REFERENCES retail.dim_date,
    product_key integer NOT NULL REFERENCES retail.dim_product,
    region_key integer NOT NULL REFERENCES retail.dim_region,
    segment text NOT NULL,
    sales numeric NOT NULL CHECK (sales >= 0),
    profit numeric NOT NULL,
    quantity integer NOT NULL CHECK (quantity > 0),
    discount numeric NOT NULL CHECK (discount BETWEEN 0 AND 1)
);
