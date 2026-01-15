
# Summary - Order Data Pipeline
This is the repo for the Order data pipeline where raw order data is consumed from a csv file, ingested with a python script that validates the incoming data before pushing the data into sql tables where additional transformations occur until a final order data set is complete for business use. 


## Folder Structure
- data/  
  - input.csv - the order data source file
- file_source/
  - file_ingestion.py - loads csv, validates, and writes to raw/staging tables
  - file_validation.py - confirms column headers and required fields are valid
- sql/
  - orders_create_tables.sql - drops/creates all sql tables in this pipeline
  - orders_build_tables.sql - builds int/fact/rejected tables after additional transformations

## Tables
- raw_orders - mirrors the csv as text
- stg_orders - adheres field types and identifies validation results
- int_orders - performs hygiene transformations and error identification
- fact_orders - final order data prepared for business use
- fact_orders_rejected - combined rejected error rows from stg and int

## Validation Rules
- reject the entire file if any required headers are missing
- reject a row if any critial required fields are missing:
  - order_id, customer_id, item_sku, quantity, unit_price

## Hygiene Rules (int_orders table)
- order_date/ship_date - adhearance to yyyy-mm-dd format, removes outliers
- quantity - must be digits only, otherwise the record is removed
- unit_price - removes non-currency values like text or special characters, rejects values that still fail checks


### How To Run
Run the following steps in terminal

- Step One - Create tables -
sqlite3 data.db < sql/orders_create_tables.sql

- Step Two - Ingest file -
python file_source/file_ingestion.py data/input.csv

- Step Three - Build downstream tables -
sqlite3 data.db < sql/orders_build_tables.sql

- Step Four - Confirm data has been loaded - 
sqlite3 data.db "select count(*) from raw_orders;"
sqlite3 data.db "select count(*) from stg_orders where is_valid = 1;"
sqlite3 data.db "select count(*) from fact_orders;"
sqlite3 data.db "select rejection_reason, count(*) from fact_orders_rejected group by rejection_reason order by count(*) desc;"


#### Limitations/Next Steps
- There are numerous standardization and field type data issues upstream that need to be resolved immediately to be able to trust the validity of the incoming data. 
- The scoping requirments for this data pipeline seem incomplete, additional review seems warranted, EX: Why is account information mixed in with financial?
- Further pipeline optimization is required due to the aformentioned issues, tool limitations, and possibly engineer limitations :(
