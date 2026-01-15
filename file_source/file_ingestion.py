import csv
import os
import sqlite3
from typing import Dict
from file_validation import validate_headers, validate_required_fields

DB_PATH = "data.db"

# Loads the CSV into raw_orders as received.
def load_csv_to_raw(csv_path: str) -> str:
    source_file = os.path.basename(csv_path)

    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()

    with open(csv_path, newline="", encoding="utf-8") as file_name:
        reader = csv.DictReader(file_name)

        for row in reader:
            cur.execute(
                """
                insert into raw_orders (
                    order_id
                    ,customer_id
                    ,customer_name
                    ,email
                    ,phone
                    ,country
                    ,state
                    ,city
                    ,address
                    ,postal_code
                    ,order_date
                    ,ship_date
                    ,ship_mode
                    ,item_sku
                    ,item_name
                    ,quantity
                    ,unit_price
                    ,currency
                    ,discount_code
                    ,order_notes
                    ,source_file
                )
                values (
                    :order_id
                    ,:customer_id
                    ,:customer_name
                    ,:email
                    ,:phone
                    ,:country
                    ,:state
                    ,:city
                    ,:address
                    ,:postal_code
                    ,:order_date
                    ,:ship_date
                    ,:ship_mode
                    ,:item_sku
                    ,:item_name
                    ,:quantity
                    ,:unit_price
                    ,:currency
                    ,:discount_code
                    ,:order_notes
                    ,:source_file
                )
                """,
                {
                    **row,
                    "source_file": source_file,
                },
            )

    conn.commit()
    conn.close()
    return source_file

# Builds stg_orders and applies validation fields
def build_staging_from_raw(source_file: str) -> Dict[str, int]:
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    cur = conn.cursor()

    cur.execute(
        """
        select
            raw_row_id
            ,order_id
            ,customer_id
            ,order_date
            ,ship_date
            ,ship_mode
            ,item_sku
            ,item_name
            ,quantity
            ,unit_price
            ,currency
            ,discount_code
            ,source_file
        from raw_orders
        where source_file = :source_file
        """,
        {"source_file": source_file},
    )

    valid_count = 0
    rejected_count = 0

    for r in cur.fetchall():
        raw_row = dict(r)

        is_valid, reasons = validate_required_fields(raw_row)
        rejection_reason = None if is_valid else ";".join(reasons)

        cur.execute(
            """
            insert into stg_orders (
                raw_row_id
                ,order_id
                ,customer_id
                ,order_date
                ,ship_date
                ,ship_mode
                ,item_sku
                ,item_name
                ,quantity
                ,unit_price
                ,currency
                ,discount_code
                ,is_valid
                ,rejection_reason
                ,source_file
            )
            values (
                :raw_row_id
                ,:order_id
                ,:customer_id
                ,:order_date
                ,:ship_date
                ,:ship_mode
                ,:item_sku
                ,:item_name
                ,:quantity
                ,:unit_price
                ,:currency
                ,:discount_code
                ,:is_valid
                ,:rejection_reason
                ,:source_file
            )
            """,
            {
                **raw_row,
                "is_valid": 1 if is_valid else 0,
                "rejection_reason": rejection_reason,
            },
        )

        if is_valid:
            valid_count += 1
        else:
            rejected_count += 1

    conn.commit()
    conn.close()

    return {"valid": valid_count, "rejected": rejected_count}

def main() -> None:
    import sys

    if len(sys.argv) != 2:
        raise ValueError("Usage: python file_source/file_ingestion.py <path_to_csv>")

    csv_path = sys.argv[1]

    # Rejects the file if headers are missing
    ok, missing = validate_headers(csv_path)
    if not ok:
        raise ValueError(f"File rejected: missing headers: {missing}")

    source_file = load_csv_to_raw(csv_path)
    results = build_staging_from_raw(source_file)

    print(f"Raw load complete for {source_file}")
    print(f"Staging complete for {source_file}: valid={results['valid']}, rejected={results['rejected']}"
    )

if __name__ == "__main__":
    main()
