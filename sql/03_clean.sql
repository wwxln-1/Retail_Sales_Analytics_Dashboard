CREATE TEMP TABLE validated_sales ON COMMIT DROP AS
WITH trimmed AS (
    SELECT source_record, btrim(row_id) row_id, btrim(order_id) order_id,
           btrim(order_date) order_date, btrim(product_id) product_id,
           btrim(product_name) product_name, btrim(category) category,
           btrim(subcategory) subcategory, btrim(region) region,
           btrim(state) state, btrim(segment) segment, btrim(sales) sales,
           btrim(profit) profit, btrim(quantity) quantity, btrim(discount) discount,
           shape_error
    FROM retail.raw_sales
), parsed AS (
    SELECT *,
           CASE WHEN row_id ~ '^[0-9]+$' AND pg_input_is_valid(row_id, 'bigint')
                THEN row_id::bigint END AS row_number_value,
           CASE WHEN order_date ~ '^[0-9]{1,2}/[0-9]{1,2}/[0-9]{4}$'
                THEN split_part(order_date, '/', 3) || '-' ||
                     lpad(split_part(order_date, '/', 1), 2, '0') || '-' ||
                     lpad(split_part(order_date, '/', 2), 2, '0')
           END AS iso_date,
           CASE WHEN sales ~ '^-?[0-9]+(\.[0-9]+)?$' AND pg_input_is_valid(sales, 'numeric')
                THEN sales::numeric END AS sales_value,
           CASE WHEN profit ~ '^-?[0-9]+(\.[0-9]+)?$' AND pg_input_is_valid(profit, 'numeric')
                THEN profit::numeric END AS profit_value,
           CASE WHEN quantity ~ '^[0-9]+$' AND pg_input_is_valid(quantity, 'integer')
                THEN quantity::integer END AS quantity_value,
           CASE WHEN discount ~ '^-?[0-9]+(\.[0-9]+)?$' AND pg_input_is_valid(discount, 'numeric')
                THEN discount::numeric END AS discount_value
    FROM trimmed
), typed AS (
    SELECT *,
           CASE WHEN pg_input_is_valid(iso_date, 'date') THEN iso_date::date END AS date_value,
           COUNT(*) OVER (PARTITION BY row_number_value) AS id_occurrences
    FROM parsed
)
SELECT source_record, row_number_value AS row_id, order_id, date_value AS order_date,
       product_id, product_name,
       CASE lower(category)
           WHEN 'furniture' THEN 'Furniture' WHEN 'office supplies' THEN 'Office Supplies'
           WHEN 'technology' THEN 'Technology' ELSE category END AS category,
       subcategory,
       CASE lower(region)
           WHEN 'central' THEN 'Central' WHEN 'east' THEN 'East'
           WHEN 'south' THEN 'South' WHEN 'west' THEN 'West' ELSE 'Unknown' END AS region,
       initcap(state) AS state,
       CASE lower(segment)
           WHEN 'consumer' THEN 'Consumer' WHEN 'corporate' THEN 'Corporate'
           WHEN 'home office' THEN 'Home Office' ELSE segment END AS segment,
       sales_value AS sales, profit_value AS profit, quantity_value AS quantity,
       discount_value AS discount,
       array_remove(ARRAY[
           shape_error,
           CASE WHEN row_number_value IS NULL OR row_number_value <= 0 THEN 'invalid Row ID'
                WHEN id_occurrences > 1 THEN 'duplicate Row ID' END,
           CASE WHEN coalesce(order_id, '') = '' THEN 'missing Order ID' END,
           CASE WHEN date_value IS NULL THEN 'invalid Order Date (M/D/YYYY)' END,
           CASE WHEN coalesce(product_id, '') = '' THEN 'missing Product ID' END,
           CASE WHEN coalesce(product_name, '') = '' THEN 'missing Product Name' END,
           CASE WHEN coalesce(category, '') = '' THEN 'missing Category' END,
           CASE WHEN coalesce(subcategory, '') = '' THEN 'missing Sub-Category' END,
           CASE WHEN coalesce(state, '') = '' THEN 'missing State' END,
           CASE WHEN coalesce(segment, '') = '' THEN 'missing Segment' END,
           CASE WHEN sales_value IS NULL OR sales_value < 0 THEN 'invalid Sales' END,
           CASE WHEN profit_value IS NULL THEN 'invalid Profit' END,
           CASE WHEN quantity_value IS NULL OR quantity_value <= 0 THEN 'invalid Quantity' END,
           CASE WHEN discount_value IS NULL OR discount_value NOT BETWEEN 0 AND 1 THEN 'invalid Discount' END
       ], NULL) AS reasons
FROM typed;

INSERT INTO retail.rejected_sales
SELECT source_record, reasons FROM validated_sales WHERE cardinality(reasons) > 0;

CREATE TEMP TABLE accepted_sales ON COMMIT DROP AS
SELECT * FROM validated_sales WHERE cardinality(reasons) = 0;

TRUNCATE retail.fact_sales, retail.dim_date, retail.dim_product, retail.dim_region;

INSERT INTO retail.dim_date
SELECT d::date, to_char(d, 'YYYY-MM'), to_char(d, 'YYYYMM')::integer
FROM generate_series(
    (SELECT min(order_date) FROM accepted_sales)::timestamp,
    (SELECT max(order_date) FROM accepted_sales)::timestamp,
    interval '1 day'
) AS dates(d);

INSERT INTO retail.dim_product
SELECT row_number() OVER (
           ORDER BY product_id COLLATE "C", product_name COLLATE "C",
                    category COLLATE "C", subcategory COLLATE "C"
       ), p.*
FROM (SELECT DISTINCT product_id, product_name, category, subcategory FROM accepted_sales) AS p;

INSERT INTO retail.dim_region
SELECT row_number() OVER (ORDER BY region COLLATE "C", state COLLATE "C"), r.*
FROM (SELECT DISTINCT region, state FROM accepted_sales) AS r;

INSERT INTO retail.fact_sales
SELECT a.row_id, a.order_id, a.order_date, p.product_key, r.region_key,
       a.segment, a.sales, a.profit, a.quantity, a.discount
FROM accepted_sales a
JOIN retail.dim_product p USING (product_id, product_name, category, subcategory)
JOIN retail.dim_region r USING (region, state);
