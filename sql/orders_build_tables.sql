/*
Summary: Builds intermediate, fact, and rejected order tables from staging
Version: 1.0.0
Created By: Mark Murphy
Last Updated: 2026-01-15
*/

-- Clears downstream tables so the pipeline is repeatable
delete from int_orders;
delete from fact_orders;
delete from fact_orders_rejected;

-- Builds int_orders with some hygiene checks
insert into int_orders (
    raw_row_id
    ,order_id
    ,customer_id
    ,order_date_clean
    ,ship_date_clean
    ,ship_mode
    ,item_sku
    ,item_name
    ,quantity_int
    ,unit_price_real
    ,currency
    ,discount_code
    ,hygiene_rejections
    ,source_file
)
select
    s.raw_row_id
    ,s.order_id
    ,s.customer_id

    -- Trying to clean up dates in maybe not the best way..
    ,case
        when s.order_date is null or trim(s.order_date) = '' then null
        when length(substr(trim(s.order_date), 1, 10)) <> 10 then null
        when substr(trim(s.order_date), 5, 1) <> '-' then null
        when substr(trim(s.order_date), 8, 1) <> '-' then null
        else substr(trim(s.order_date), 1, 10)
     end as order_date_clean

    -- same with ship dates..
    ,case
        when s.ship_date is null or trim(s.ship_date) = '' then null
        when length(substr(trim(s.ship_date), 1, 10)) <> 10 then null
        when substr(trim(s.ship_date), 5, 1) <> '-' then null
        when substr(trim(s.ship_date), 8, 1) <> '-' then null
        else substr(trim(s.ship_date), 1, 10)
     end as ship_date_clean

    ,s.ship_mode
    ,s.item_sku
    ,s.item_name

    -- Rejecting anything thats not a number 0-9
    ,case
        when s.quantity is null or trim(s.quantity) = '' then null
        when trim(s.quantity) glob '*[^0-9]*' then null
        else cast(trim(s.quantity) as integer)
    end as quantity_int


    -- Cleaning the unit price data up in ridiculous ways. 
    ,case
        when unit_price_cleaned is null or unit_price_cleaned = '' then null
        when lower(unit_price_cleaned) = 'nan' then null
        when length(unit_price_cleaned) >= 3
             and substr(unit_price_cleaned, length(unit_price_cleaned) - 2, 1) = ',' then null
        when unit_price_cleaned glob '*[^0-9.,]*' then null
        else cast(replace(unit_price_cleaned, ',', '.') as real)
     end as unit_price_real

    ,s.currency
    ,s.discount_code

    -- Unifiying rejections into a singular column for cleaner insert conditions.
    ,case
        when s.order_date is not null and trim(s.order_date) <> ''
             and (length(substr(trim(s.order_date), 1, 10)) <> 10
                  or substr(trim(s.order_date), 5, 1) <> '-'
                  or substr(trim(s.order_date), 8, 1) <> '-') then 'bad_order_date'

        when s.ship_date is not null and trim(s.ship_date) <> ''
             and (length(substr(trim(s.ship_date), 1, 10)) <> 10
                  or substr(trim(s.ship_date), 5, 1) <> '-'
                  or substr(trim(s.ship_date), 8, 1) <> '-') then 'bad_ship_date'

        when s.quantity is null or trim(s.quantity) = '' then 'quantity_missing'
        when trim(s.quantity) glob '*[^0-9]*' then 'quantity_not_integer'

        when unit_price_cleaned is null or unit_price_cleaned = '' then 'unit_price_missing_after_clean'
        when lower(unit_price_cleaned) = 'nan' then 'unit_price_nan'
        when length(unit_price_cleaned) >= 3
             and substr(unit_price_cleaned, length(unit_price_cleaned) - 2, 1) = ',' then 'unit_price_bad_comma_position'
        when unit_price_cleaned glob '*[^0-9.,]*' then 'unit_price_invalid_chars'
        else null
     end as hygiene_rejections

    ,s.source_file

from (
    select
        stg.*
        ,trim(
            replace(
                replace(
                    replace(
                        replace(
                            replace(
                                replace(
                                    replace(
                                        replace(
                                            replace(
                                                lower(trim(stg.unit_price))
                                                ,'usd',''
                                            ),'eur',''
                                        ),'jpy',''
                                    ),'gbp',''
                                ),'$',''
                            ),'€',''
                        ),'¥',''
                    ),'£',''
                ),' ',''
            )
        ) as unit_price_cleaned
    from stg_orders stg
    where stg.is_valid = 1
) s;

-- Insert fact table with only valid rows
insert into fact_orders (
    raw_row_id
    ,order_id
    ,customer_id
    ,order_date_clean
    ,ship_date_clean
    ,ship_mode
    ,item_sku
    ,item_name
    ,quantity_int
    ,unit_price_real
    ,currency
    ,discount_code
    ,source_file
)
select
    raw_row_id
    ,order_id
    ,customer_id
    ,order_date_clean
    ,ship_date_clean
    ,ship_mode
    ,item_sku
    ,item_name
    ,quantity_int
    ,unit_price_real
    ,currency
    ,discount_code
    ,source_file
from int_orders
where hygiene_rejections is null;

-- Insert rejected order data from stg and int builds
insert into fact_orders_rejected (
    raw_row_id
    ,order_id
    ,customer_id
    ,rejection_reason
    ,source_file
)
select
    raw_row_id
    ,order_id
    ,customer_id
    ,rejection_reason
    ,source_file
from stg_orders
where is_valid = 0

union all

select
    raw_row_id
    ,order_id
    ,customer_id
    ,hygiene_rejections as rejection_reason
    ,source_file
from int_orders
where hygiene_rejections is not null;
