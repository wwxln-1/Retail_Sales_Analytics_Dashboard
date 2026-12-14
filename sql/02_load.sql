TRUNCATE retail.rejected_sales, retail.raw_sales;
\copy retail.raw_sales FROM 'data/processed/staging.csv' WITH (FORMAT csv, HEADER MATCH, ENCODING 'UTF8')
