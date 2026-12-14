"""Compare PostgreSQL results with an independent calculation on the source CSV."""
import argparse
import csv
from decimal import Decimal
from pathlib import Path

METRICS = ("revenue", "profit", "margin", "orders", "units", "average_order")
TOLERANCE = Decimal("0.000001")


def read(path, encoding="utf-8-sig"):
    with path.open(encoding=encoding, newline="") as stream:
        return list(csv.DictReader(stream))


def metrics(rows):
    revenue = sum((Decimal(row["Sales"]) for row in rows), Decimal(0))
    profit = sum((Decimal(row["Profit"]) for row in rows), Decimal(0))
    orders = len({row["Order ID"].strip() for row in rows})
    units = sum(int(row["Quantity"]) for row in rows)
    return revenue, profit, profit / revenue if revenue else None, orders, units, revenue / orders if orders else None


def external(path, column):
    if not path.is_file():
        return {}
    return {(row["scenario"], row["metric"]): Decimal(row[column]) for row in read(path)}


def matches(actual, expected):
    if actual is None or expected is None:
        return actual is expected
    return abs(actual - expected) <= TOLERANCE


def main(source, processed, output):
    raw = read(source, "cp1252")
    slices = {
        "all": raw,
        "2017-11 West": [row for row in raw if row["Order Date"].startswith("11/")
                         and row["Order Date"].endswith("/2017") and row["Region"] == "West"],
    }
    sql = {row["scenario"]: row for row in read(processed / "sql_metrics.csv")}
    excel = external(processed / "excel_metrics.csv", "excel")
    power_bi = external(processed / "powerbi_metrics.csv", "powerbi")
    failed = False
    with output.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(("scenario", "metric", "postgresql", "python_source", "excel", "power_bi",
                         "excel_minus_sql", "power_bi_minus_sql", "status"))
        for scenario, rows in slices.items():
            for name, expected in zip(METRICS, metrics(rows)):
                baseline = Decimal(sql[scenario][name])
                key = (scenario, name)
                others = [excel.get(key), power_bi.get(key)]
                if not matches(baseline, expected) or any(value is not None and not matches(value, baseline)
                                                          for value in others):
                    status = "FAIL"
                    failed = True
                else:
                    missing = [label for label, value in zip(("Excel", "Power BI"), others) if value is None]
                    status = "PASS" if not missing else "SQL/Python PASS; pending: " + ", ".join(missing)
                differences = [value - baseline if value is not None else None for value in others]
                writer.writerow((scenario, name, baseline, expected, *others, *differences, status))
    if failed:
        raise SystemExit("A comparison exceeded the reconciliation tolerance.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=Path("data/raw/Sample - Superstore.csv"))
    parser.add_argument("--processed", type=Path, default=Path("data/processed"))
    parser.add_argument("--output", type=Path, default=Path("reports/checks.csv"))
    args = parser.parse_args()
    main(args.source, args.processed, args.output)
