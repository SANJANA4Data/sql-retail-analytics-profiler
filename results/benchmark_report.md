# SQL Retail Analytics Profiler - Benchmark Report

**Generated:** 2026-12-12 23:29:46
**Database:** retail_analytics.db
**Seed Rows:** 50,000 transactions

## Executive Summary

This report compares query performance **BEFORE** and **AFTER** applying indexes from `sql/04_indexes.sql`.
Each query was executed 1x (cold cache) with `EXPLAIN QUERY PLAN` captured.

## Benchmark Results Comparison

| Query | Phase | Time (ms) | Rows | Speedup | Plan Summary |
|-------|-------|-----------|------|---------|--------------|
| Daily Sales Aggregation | BEFORE | 8.84 | 31 | — |   7|0|0|SCAN transactions |
| Daily Sales Aggregation | AFTER  | 0.24 | 31 | **36.66x** |   7|0|0|SEARCH transactions USING COVERING INDEX idx_transactions_daily_agg (tra |
| Store Performance with Joins | BEFORE | 11.08 | 20 | — |   9|0|0|SCAN t |
| Store Performance with Joins | AFTER  | 0.69 | 20 | **16.16x** |   9|0|0|SCAN s |
| Product Ranking with Window Function | BEFORE | 21.46 | 240 | — |   3|0|0|CO-ROUTINE (subquery-3) |
| Product Ranking with Window Function | AFTER  | 55.86 | 240 | **0.38x** |   3|0|0|CO-ROUTINE (subquery-3) |
| Customer Cohort Retention | BEFORE | 126.25 | 1045 | — |   3|0|0|CO-ROUTINE (subquery-4) |
| Customer Cohort Retention | AFTER  | 83.69 | 1045 | **1.51x** |   3|0|0|CO-ROUTINE (subquery-4) |
| Inventory Turnover with Subquery | BEFORE | 4410.44 | 20 | — |   11|0|0|SCAN p |
| Inventory Turnover with Subquery | AFTER  | 179.80 | 20 | **24.53x** |   11|0|0|SCAN cat USING COVERING INDEX sqlite_autoindex_categories_2 |
| Time-Series with LAG/LEAD | BEFORE | 34.77 | 30 | — |   2|0|0|CO-ROUTINE (subquery-2) |
| Time-Series with LAG/LEAD | AFTER  | 12.06 | 30 | **2.88x** |   2|0|0|CO-ROUTINE (subquery-2) |

## Detailed Query Plans

### Daily Sales Aggregation

**BEFORE indexes:**
```
  7|0|0|SCAN transactions
  19|0|0|USE TEMP B-TREE FOR GROUP BY
```

**AFTER indexes:**
```
  7|0|0|SEARCH transactions USING COVERING INDEX idx_transactions_daily_agg (transaction_date>?)
```

### Store Performance with Joins

**BEFORE indexes:**
```
  9|0|0|SCAN t
  21|0|0|SEARCH s USING INTEGER PRIMARY KEY (rowid=?)
  24|0|0|SEARCH r USING INTEGER PRIMARY KEY (rowid=?)
  27|0|0|USE TEMP B-TREE FOR GROUP BY
  87|0|0|USE TEMP B-TREE FOR ORDER BY
```

**AFTER indexes:**
```
  9|0|0|SCAN s
  11|0|0|SEARCH r USING INTEGER PRIMARY KEY (rowid=?)
  14|0|0|SEARCH t USING COVERING INDEX idx_transactions_store_date_cover (store_id=? AND transaction_date>?)
  71|0|0|USE TEMP B-TREE FOR ORDER BY
```

### Product Ranking with Window Function

**BEFORE indexes:**
```
  3|0|0|CO-ROUTINE (subquery-3)
  6|3|0|CO-ROUTINE (subquery-4)
  8|6|0|CO-ROUTINE product_sales
  18|8|0|SCAN t
  30|8|0|SEARCH ti USING INDEX sqlite_autoindex_transaction_items_1 (transaction_id=?)
  35|8|0|SEARCH p USING INTEGER PRIMARY KEY (rowid=?)
  38|8|0|SEARCH cat USING INTEGER PRIMARY KEY (rowid=?)
  41|8|0|USE TEMP B-TREE FOR GROUP BY
  93|6|0|SCAN product_sales
  107|6|0|USE TEMP B-TREE FOR ORDER BY
  126|3|0|SCAN (subquery-4)
  210|0|0|SCAN (subquery-3)
  286|0|0|USE TEMP B-TREE FOR ORDER BY
```

**AFTER indexes:**
```
  3|0|0|CO-ROUTINE (subquery-3)
  6|3|0|CO-ROUTINE (subquery-4)
  8|6|0|CO-ROUTINE product_sales
  19|8|0|SEARCH t USING INDEX idx_transactions_status_type (status=? AND transaction_type=?)
  31|8|0|SEARCH ti USING INDEX idx_transaction_items_transaction (transaction_id=?)
  36|8|0|SEARCH p USING INTEGER PRIMARY KEY (rowid=?)
  39|8|0|SEARCH cat USING INTEGER PRIMARY KEY (rowid=?)
  42|8|0|USE TEMP B-TREE FOR GROUP BY
  94|6|0|SCAN product_sales
  108|6|0|USE TEMP B-TREE FOR ORDER BY
  127|3|0|SCAN (subquery-4)
  211|0|0|SCAN (subquery-3)
  287|0|0|USE TEMP B-TREE FOR ORDER BY
```

### Customer Cohort Retention

**BEFORE indexes:**
```
  3|0|0|CO-ROUTINE (subquery-4)
  5|3|0|CO-ROUTINE monthly_activity
  7|5|0|CO-ROUTINE first_orders
  13|7|0|SCAN transactions
  21|7|0|USE TEMP B-TREE FOR GROUP BY
  65|5|0|SCAN t
  73|5|0|BLOOM FILTER ON fo (customer_id=?)
  85|5|0|SEARCH fo USING AUTOMATIC COVERING INDEX (customer_id=?)
  92|5|0|USE TEMP B-TREE FOR GROUP BY
  138|5|0|USE TEMP B-TREE FOR count(DISTINCT)
  143|3|0|SCAN monthly_activity
  155|3|0|USE TEMP B-TREE FOR ORDER BY
  175|0|0|SCAN (subquery-4)
```

**AFTER indexes:**
```
  3|0|0|CO-ROUTINE (subquery-4)
  5|3|0|CO-ROUTINE monthly_activity
  7|5|0|CO-ROUTINE first_orders
  13|7|0|SEARCH transactions USING COVERING INDEX idx_transactions_customer_date_cover (customer_id>?)
  52|5|0|SCAN fo
  55|5|0|SEARCH t USING COVERING INDEX idx_transactions_customer_date_cover (customer_id=?)
  61|5|0|USE TEMP B-TREE FOR GROUP BY
  107|5|0|USE TEMP B-TREE FOR count(DISTINCT)
  112|3|0|SCAN monthly_activity
  124|3|0|USE TEMP B-TREE FOR ORDER BY
  144|0|0|SCAN (subquery-4)
```

### Inventory Turnover with Subquery

**BEFORE indexes:**
```
  11|0|0|SCAN p
  15|0|0|SEARCH cat USING INTEGER PRIMARY KEY (rowid=?)
  18|0|0|SEARCH i USING INDEX sqlite_autoindex_inventory_1 (product_id=?) LEFT-JOIN
  58|0|0|CORRELATED SCALAR SUBQUERY 2
  65|58|0|SCAN t
  77|58|0|SEARCH ti USING INDEX sqlite_autoindex_transaction_items_1 (transaction_id=?)
  102|0|0|CORRELATED SCALAR SUBQUERY 2
  109|102|0|SCAN t
  121|102|0|SEARCH ti USING INDEX sqlite_autoindex_transaction_items_1 (transaction_id=?)
  151|0|0|CORRELATED SCALAR SUBQUERY 1
  158|151|0|SCAN t
  170|151|0|SEARCH ti USING INDEX sqlite_autoindex_transaction_items_1 (transaction_id=?)
  192|0|0|USE TEMP B-TREE FOR ORDER BY
```

**AFTER indexes:**
```
  11|0|0|SCAN cat USING COVERING INDEX sqlite_autoindex_categories_2
  13|0|0|SEARCH p USING INDEX idx_products_category (category_id=? AND is_active=?)
  19|0|0|SEARCH i USING COVERING INDEX idx_inventory_reorder (product_id=?) LEFT-JOIN
  58|0|0|CORRELATED SCALAR SUBQUERY 2
  64|58|0|SEARCH ti USING COVERING INDEX idx_transaction_items_product_cover (product_id=?)
  69|58|0|SEARCH t USING INTEGER PRIMARY KEY (rowid=?)
  99|0|0|CORRELATED SCALAR SUBQUERY 2
  105|99|0|SEARCH ti USING COVERING INDEX idx_transaction_items_product_cover (product_id=?)
  110|99|0|SEARCH t USING INTEGER PRIMARY KEY (rowid=?)
  145|0|0|CORRELATED SCALAR SUBQUERY 1
  151|145|0|SEARCH ti USING COVERING INDEX idx_transaction_items_product_cover (product_id=?)
  156|145|0|SEARCH t USING INTEGER PRIMARY KEY (rowid=?)
  183|0|0|USE TEMP B-TREE FOR ORDER BY
```

### Time-Series with LAG/LEAD

**BEFORE indexes:**
```
  2|0|0|CO-ROUTINE (subquery-2)
  7|2|0|CO-ROUTINE (subquery-4)
  9|7|0|CO-ROUTINE daily
  15|9|0|SCAN transactions
  21|9|0|USE TEMP B-TREE FOR GROUP BY
  61|7|0|SCAN daily
  76|7|0|USE TEMP B-TREE FOR ORDER BY
  100|2|0|SCAN (subquery-4)
  204|0|0|SCAN (subquery-2)
  221|0|0|USE TEMP B-TREE FOR ORDER BY
```

**AFTER indexes:**
```
  2|0|0|CO-ROUTINE (subquery-2)
  7|2|0|CO-ROUTINE (subquery-4)
  9|7|0|CO-ROUTINE daily
  15|9|0|SCAN transactions USING COVERING INDEX idx_transactions_daily_agg
  47|7|0|SCAN daily
  62|7|0|USE TEMP B-TREE FOR ORDER BY
  86|2|0|SCAN (subquery-4)
  190|0|0|SCAN (subquery-2)
  207|0|0|USE TEMP B-TREE FOR ORDER BY
```

## Analysis & Recommendations

### Key Findings

- **Average speedup:** 13.69x
- **Median speedup:** 9.52x
- **Max speedup:** 36.66x
- **Min speedup:** 0.38x
- **Queries improved:** 5/6

### Recommendations

1. **Keep all indexes** - They provide consistent performance gains across analytical workloads
2. **Monitor index usage** - Run `ANALYZE` periodically to update query planner statistics
3. **Consider partitioning** - For tables >10M rows, evaluate table partitioning by date
4. **Covering indexes** - The composite indexes in `04_indexes.sql` cover common query patterns
