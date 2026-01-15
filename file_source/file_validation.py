import csv
from typing import Dict, List, Tuple


# Critical fields must have values for a row to be usable
REQUIRED_FIELDS = [
    "order_id",
    "customer_id",
    "item_sku",
    "quantity",
    "unit_price",
]


def _is_blank(value) -> bool:
    """
    Treat empty, whitespace, NULL, or NaN values as missing.
    """
    if value is None:
        return True

    text = str(value).strip()
    if text == "":
        return True

    return text.lower() in {"null", "nan"}


def validate_headers(csv_path: str) -> Tuple[bool, List[str]]:
    """
    Reject the entire file if any column headers are missing.
    """
    with open(csv_path, newline="", encoding="utf-8") as file:
        reader = csv.reader(file)
        header_row = next(reader, None)

    if not header_row:
        return False, ["no_headers_found"]

    # All headers found in the file are required
    expected_headers = {h.strip() for h in header_row}
    actual_headers = set(header_row)

    missing_headers = sorted(list(expected_headers - actual_headers))
    return len(missing_headers) == 0, missing_headers


def validate_required_fields(row: Dict[str, str]) -> Tuple[bool, List[str]]:
    """
    Reject the row if any required fields are blank.
    """
    reasons: List[str] = []

    for field in REQUIRED_FIELDS:
        if _is_blank(row.get(field)):
            reasons.append(f"{field}_missing")

    return len(reasons) == 0, reasons
