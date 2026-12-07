   -- Overview: 2025 headline numbers
   -- Result: 3,007,599 order lines, 2,243 stores, 234 vendors, $515.6M total sales
   
   SELECT COUNT(*)                  AS total_orders,
          COUNT(DISTINCT store_no)  AS num_stores,
          COUNT(DISTINCT vendor_name) AS num_vendors,
          ROUND(SUM(sales_dollars)) AS total_sales_usd
   FROM orders;

 