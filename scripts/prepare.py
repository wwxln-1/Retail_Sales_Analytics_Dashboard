"""Map the source CSV to a fixed PostgreSQL staging format without changing it."""
import argparse
import csv
import hashlib
import io
import json
from pathlib import Path

FIELDS = {
    "Row ID": "row_id", "Order ID": "order_id", "Order Date": "order_date",
    "Product ID": "product_id", "Product Name": "product_name",
    "Category": "category", "Sub-Category": "subcategory", "Region": "region",
    "State": "state", "Segment": "segment", "Sales": "sales", "Profit": "profit",
    "Quantity": "quantity", "Discount": "discount",
}


def prepare(source, output, encoding):
    content = source.read_bytes()
    reader = csv.DictReader(io.StringIO(content.decode(encoding), newline=""), strict=True)
    if not reader.fieldnames or len(set(reader.fieldnames)) != len(reader.fieldnames):
        raise ValueError("CSV header is missing or contains duplicates")
    missing = FIELDS.keys() - set(reader.fieldnames)
    if missing:
        raise ValueError("Missing required columns: " + ", ".join(sorted(missing)))
    output.mkdir(parents=True, exist_ok=True)
    count = 0
    temporary = output / "staging.csv.tmp"
    try:
        with temporary.open("w", encoding="utf-8", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(["source_record", *FIELDS.values(), "shape_error"])
            for count, row in enumerate(reader, start=1):
                malformed = None in row or any(value is None for value in row.values())
                writer.writerow([count, *(row[key] for key in FIELDS), "column count" if malformed else ""])
        temporary.replace(output / "staging.csv")
    finally:
        temporary.unlink(missing_ok=True)
    metadata = {
        "file": source.name, "encoding": encoding, "records": count,
        "sha256": hashlib.sha256(content).hexdigest(),
    }
    (output / "input.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(metadata))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--output", type=Path, default=Path("data/processed"))
    parser.add_argument("--encoding", default="cp1252")
    args = parser.parse_args()
    prepare(args.source, args.output, args.encoding)
