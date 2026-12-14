DO $$
BEGIN
    IF (SELECT count(*) FROM retail.raw_sales) <>
       (SELECT count(*) FROM retail.fact_sales) + (SELECT count(*) FROM retail.rejected_sales) THEN
        RAISE EXCEPTION 'Raw count differs from accepted plus rejected';
    END IF;
    IF (SELECT count(*) FROM retail.fact_sales) <> (SELECT count(*) FROM retail.sales_detail)
       OR (SELECT sum(sales) FROM retail.fact_sales) IS DISTINCT FROM
          (SELECT sum(sales) FROM retail.sales_detail)
       OR (SELECT sum(sales) FROM accepted_sales) IS DISTINCT FROM
          (SELECT sum(sales) FROM retail.fact_sales) THEN
        RAISE EXCEPTION 'Dimensions changed the fact count or revenue';
    END IF;
END $$;

SELECT (SELECT count(*) FROM retail.raw_sales) AS source_records,
       (SELECT count(*) FROM retail.fact_sales) AS accepted,
       (SELECT count(*) FROM retail.rejected_sales) AS rejected,
       (SELECT count(*) FROM retail.sales_detail WHERE region = 'Unknown') AS unknown_region,
       (SELECT min(order_date) FROM retail.fact_sales) AS first_date,
       (SELECT max(order_date) FROM retail.fact_sales) AS last_date;
