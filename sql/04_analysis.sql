CREATE OR REPLACE VIEW retail.sales_detail AS
SELECT f.*, d.year_month, d.month_sort, p.product_id, p.product_name,
       p.category, p.subcategory, r.region, r.state,
       CASE WHEN discount = 0 THEN 1 WHEN discount <= 0.1 THEN 2
            WHEN discount <= 0.2 THEN 3 ELSE 4 END AS discount_group
FROM retail.fact_sales f
JOIN retail.dim_date d USING (order_date)
JOIN retail.dim_product p USING (product_key)
JOIN retail.dim_region r USING (region_key);

CREATE OR REPLACE FUNCTION retail.filtered_sales(
    from_date date DEFAULT NULL, to_date date DEFAULT NULL, region_filter text DEFAULT NULL,
    category_filter text DEFAULT NULL, segment_filter text DEFAULT NULL
) RETURNS SETOF retail.sales_detail LANGUAGE sql STABLE AS $$
    SELECT s.* FROM retail.sales_detail s
    WHERE (from_date IS NULL OR s.order_date >= from_date)
      AND (to_date IS NULL OR s.order_date <= to_date)
      AND (region_filter IS NULL OR s.region = region_filter)
      AND (category_filter IS NULL OR s.category = category_filter)
      AND (segment_filter IS NULL OR s.segment = segment_filter);
$$;

CREATE OR REPLACE FUNCTION retail.metrics(
    from_date date DEFAULT NULL, to_date date DEFAULT NULL, region_filter text DEFAULT NULL,
    category_filter text DEFAULT NULL, segment_filter text DEFAULT NULL
) RETURNS TABLE (
    revenue numeric, profit numeric, margin numeric, orders bigint, units bigint, average_order numeric
) LANGUAGE sql STABLE AS $$
    SELECT sum(sales), sum(profit), sum(profit) / nullif(sum(sales), 0),
           count(DISTINCT order_id), sum(quantity),
           sum(sales) / nullif(count(DISTINCT order_id), 0)
    FROM retail.filtered_sales(from_date, to_date, region_filter, category_filter, segment_filter);
$$;

-- Create a session-scoped analysis slice after every import.
CREATE TEMP VIEW selected_sales AS
SELECT * FROM retail.filtered_sales();
\ir queries.psql
