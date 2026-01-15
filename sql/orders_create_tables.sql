/*
Summary: Orders ingestion pipeline table creation
Version: 1.0.0
Created By: Mark Murphy
Last Updated: 2026-01-15
*/

drop table if exists raw_orders;
drop table if exists stg_orders;
drop table if exists int_orders;
drop table if exists fact_orders;
drop table if exists fact_orders_rejected;

-- The raw_orders table mirrors the CSV as TEXT to retain the original data.
create table raw_orders (
    raw_row_id integer primary key autoincrement
    ,order_id text
    ,customer_id text
    ,customer_name text
    ,email text
    ,phone text
    ,country text
    ,state text
    ,city text
    ,address text
    ,postal_code text
    ,order_date text
    ,ship_date text
    ,ship_mode text
    ,item_sku text
    ,item_name text
    ,quantity text
    ,unit_price text
    ,currency text
    ,discount_code text
    ,order_notes text
    ,source_file text not null
    ,ingested_at text not null default (datetime('now'))
);

-- The stg_orders table established that data and applies field types
create table stg_orders (
    stg_row_id integer primary key autoincrement

    ,raw_row_id integer

    ,order_id text
    ,customer_id text
    ,order_date text
    ,ship_date text
    ,ship_mode text
    ,item_sku text
    ,item_name text
    ,quantity text
    ,unit_price text
    ,currency text
    ,discount_code text

    ,is_valid integer not null
    ,rejection_reason text

    ,source_file text not null
    ,ingested_at text not null default (datetime('now'))
);

-- The int_orders table reduces the csv input to only the required data and performs hygiene checks.
create table int_orders (
    int_row_id integer primary key autoincrement
    ,raw_row_id integer
    ,order_id text
    ,customer_id text
    ,order_date_clean text
    ,ship_date_clean text
    ,ship_mode text
    ,item_sku text
    ,item_name text
    ,quantity_int integer
    ,unit_price_real real
    ,currency text
    ,discount_code text
    ,hygiene_rejections text
    ,source_file text not null
    ,ingested_at text not null default (datetime('now'))
);

-- The fact_orders table lands with the final dataset ready for use.
create table fact_orders (
    fact_row_id integer primary key autoincrement
    ,raw_row_id integer
    ,order_id text
    ,customer_id text
    ,order_date_clean text
    ,ship_date_clean text
    ,ship_mode text
    ,item_sku text
    ,item_name text
    ,quantity_int integer
    ,unit_price_real real
    ,currency text
    ,discount_code text
    ,source_file text not null
    ,ingested_at text not null default (datetime('now'))
);

-- The fact_orders_rejected table combines rejected data from stg_orders and int_orders
create table fact_orders_rejected (
    rejected_id integer primary key autoincrement
    ,raw_row_id integer
    ,order_id text
    ,customer_id text
    ,rejection_reason text not null
    ,source_file text not null
    ,ingested_at text not null default (datetime('now'))
);
