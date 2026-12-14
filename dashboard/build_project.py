"""Write an editable Power BI Project from the checked PostgreSQL export."""
import argparse
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
FABRIC = "https://developer.microsoft.com/json-schemas/fabric/item/report"
ROOT = HERE
REPORT = "retail.Report"
MODEL = "retail.SemanticModel"
PAGES = ["Overview", "Products", "Discount"]
NAVY = "#152D4F"
BLUE = "#2555A7"
WHITE = "#FFFFFF"
LIGHT = "#E0E8F3"
NUMBER = "#,##0.00;-#,##0.00"
INTEGER = "#,##0"
PERCENT = "0.00%;-0.00%"


def write(path, data):
    destination = ROOT / path
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def schema(kind, schema_version, **props):
    return {"$schema": f"{FABRIC}/definition/{kind}/{schema_version}/schema.json", **props}


def model(data_dir):
    types = {
        "string": "type text", "int64": "Int64.Type", "decimal": "Currency.Type",
        "double": "type number", "dateTime": "type date",
    }
    columns = {
        "FactSales": ("fact_sales.csv", {
            "row_id": "int64", "order_id": "string", "order_date": "dateTime",
            "product_key": "int64", "region_key": "int64", "segment": "string",
            "sales": "decimal", "profit": "decimal", "quantity": "int64", "discount": "double",
            "Chegirma guruhi": "string",
        }),
        "DimDate": ("dim_date.csv", {"order_date": "dateTime", "year_month": "string", "month_sort": "int64"}),
        "DimProduct": ("dim_product.csv", {
            "product_key": "int64", "product_id": "string", "product_name": "string",
            "category": "string", "subcategory": "string", "Mahsulot": "string",
        }),
        "DimRegion": ("dim_region.csv", {"region_key": "int64", "region": "string", "state": "string"}),
    }
    derived = {
        "Chegirma guruhi": 'if [discount] = 0 then "0%" else if [discount] <= 0.1 then "0% < d ≤ 10%" else if [discount] <= 0.2 then "10% < d ≤ 20%" else "20% < d"',
        "Mahsulot": '[product_name] & " [" & Text.From([product_key]) & "]"',
    }
    keys = {"DimDate": "order_date", "DimProduct": "product_key", "DimRegion": "region_key"}
    dax = (HERE / "measures.dax").read_text(encoding="utf-8")
    measures = []
    for line in dax.splitlines():
        if " =" in line and not line.startswith(("VAR ", "RETURN ")):
            name, expression = line.split(" =", 1)
            expression = expression.lstrip()
            measure = {"name": name, "expression": expression}
            if name in {"Dona", "Buyurtmalar", "Top 10 dona"}:
                measure["formatString"] = INTEGER
            elif name in {"Marja", "Zararli mahsulot marjasi"}:
                measure["formatString"] = PERCENT
            elif name not in {"Holat", "Davr"}:
                measure["formatString"] = NUMBER
            measures.append(measure)
        else:
            measures[-1]["expression"] += "\n" + line
    table_models = []
    for name, (filename, fields) in columns.items():
        column_models = []
        for field, typ in fields.items():
            column = {"name": field, "dataType": typ, "sourceColumn": field, "summarizeBy": "none"}
            if field == keys.get(name):
                column["isKey"] = True
            if field == "year_month":
                column["sortByColumn"] = "month_sort"
            if typ == "dateTime":
                column["formatString"] = "yyyy-MM-dd"
            column_models.append(column)
        m_types = ", ".join('{"' + field + '", ' + types[typ] + '}' for field, typ in fields.items() if field not in derived)
        expression = [
            "let",
            f'    Raw = Csv.Document(File.Contents(RetailDataFolder & "/{filename}"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),',
            "    Headers = Table.PromoteHeaders(Raw, [PromoteAllScalars=true]),",
            '    Typed = Table.TransformColumnTypes(Headers, {' + m_types + '}, "en-US"),',
        ]
        step = "Typed"
        for field in fields.keys() & derived.keys():
            expression.append(f'    Added = Table.AddColumn({step}, "{field}", each {derived[field]}, type text),')
            step = "Added"
        expression[-1] = expression[-1].removesuffix(",")
        expression += ["in", f"    {step}"]
        table = {"name": name, "columns": column_models, "partitions": [
            {"name": name, "mode": "import", "source": {"type": "m", "expression": expression}},
        ]}
        if name == "FactSales":
            table["measures"] = measures
        table_models.append(table)
    relationships = [
        {"name": f"FactSales_{name}", "fromTable": "FactSales", "fromColumn": field,
         "toTable": name, "toColumn": field, "crossFilteringBehavior": "oneDirection"}
        for name, field in keys.items()
    ]
    folder = str(data_dir).replace("\\", "/").replace('"', '""')
    parameter = f'"{folder}" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]'
    write(f"{MODEL}/definition.pbism", {"version": "1.0", "settings": {}})
    write(f"{MODEL}/model.bim", {
        "name": "RetailSales", "compatibilityLevel": 1601,
        "model": {"culture": "en-US", "defaultPowerBIDataSourceVersion": "powerBI_V3",
                  "sourceQueryCulture": "en-US", "tables": table_models, "relationships": relationships,
                  "expressions": [{"name": "RetailDataFolder", "kind": "m", "expression": parameter}]},
    })


def literal(value):
    if isinstance(value, bool):
        value = str(value).lower()
    elif isinstance(value, int):
        value = f"{value}D"
    else:
        value = "'" + value.replace("'", "''") + "'"
    return {"expr": {"Literal": {"Value": value}}}


def fill(color):
    return {"solid": {"color": literal(color)}}


def field(table, name, measure=False):
    return {"Measure" if measure else "Column": {
        "Expression": {"SourceRef": {"Entity": table}}, "Property": name,
    }}


def projection(item):
    table, name, *kind = item
    return {"field": field(table, name, bool(kind)), "queryRef": f"{table}.{name}", "nativeQueryRef": name}


def title_properties(title):
    return {"title": [{"properties": {
        "show": literal(bool(title)), "text": literal(title), "fontColor": fill(NAVY), "fontSize": literal(13),
    }}]}


def visual(page, name, kind, pos, roles=None, title="", sort=None, extras=None):
    x, y, width, height = pos
    spec = {"visualType": kind, "visualContainerObjects": title_properties(title)}
    if roles:
        query = {"queryState": {
            role: {"projections": [projection(item) for item in items]} for role, items in roles.items()
        }}
        if sort:
            item, direction = sort
            query["sortDefinition"] = {"sort": [{"field": projection(item)["field"], "direction": direction}]}
        spec["query"] = query
    if extras:
        spec.update(extras)
    write(f"{REPORT}/definition/pages/{page}/visuals/{name}/visual.json", schema(
        "visualContainer", "2.0.0", name=name,
        position={"x": x, "y": y, "z": y * 100 + x, "height": height, "width": width, "tabOrder": y * 100 + x},
        visual=spec,
    ))


def text_box(page, name, pos, text, size, color=NAVY):
    paragraphs = [{"textRuns": [{"value": text, "textStyle": {
        "fontFamily": "Segoe UI", "fontSize": f"{size}pt", "color": color, "fontWeight": "bold",
    }}]}]
    visual(page, name, "textbox", pos, extras={"objects": {"general": [{"properties": {"paragraphs": paragraphs}}]}})


def measure(name):
    return ("FactSales", name, True)


def card(page, name, pos, metric, title=None):
    visual(page, name, "card", pos, {"Values": [measure(metric)]}, title=title or metric,
           extras={"objects": {"labels": [{"properties": {"labelColor": fill(BLUE),
                                                          "fontSize": literal(21),
                                                          "labelDisplayUnits": literal(1)}}],
                               "categoryLabels": [{"properties": {"show": literal(False)}}]}})


def chart(page, name, kind, pos, category, metric, title, descending=False):
    target = measure(metric)
    sort = (target, "Descending") if descending else (category, "Ascending")
    visual(page, name, kind, pos, {"Category": [category], "Y": [target]}, title, sort,
           extras={"objects": {"dataPoint": [{"properties": {"defaultColor": fill(BLUE)}}]}})


def report():
    write("retail.pbip", {
        "$schema": "https://developer.microsoft.com/json-schemas/fabric/pbip/pbipProperties/1.0.0/schema.json",
        "version": "1.0", "artifacts": [{"report": {"path": REPORT}}], "settings": {"enableAutoRecovery": True},
    })
    write(f"{REPORT}/definition.pbir", {
        "$schema": f"{FABRIC}/definitionProperties/2.0.0/schema.json",
        "version": "4.0", "datasetReference": {"byPath": {"path": f"../{MODEL}"}},
    })
    write(f"{REPORT}/definition/version.json", schema("versionMetadata", "1.0.0", version="2.0.0"))
    write(f"{REPORT}/definition/report.json", schema(
        "report", "1.0.0", layoutOptimization="None", themeCollection={
            "baseTheme": {"name": "CY24SU02", "reportVersionAtImport": "5.57", "type": "SharedResources"},
        },
    ))
    write(f"{REPORT}/definition/pages/pages.json", schema(
        "pagesMetadata", "1.0.0", pageOrder=PAGES, activePageName=PAGES[0],
    ))
    for page, label in zip(PAGES, ("Umumiy natijalar", "Mahsulot va hudud", "Chegirma va zarar")):
        write(f"{REPORT}/definition/pages/{page}/page.json", schema(
            "page", "2.0.0", name=page, displayName=label, displayOption="FitToPage", width=1280, height=720,
            objects={"background": [{"properties": {"color": fill(WHITE), "transparency": literal(0)}}]},
        ))
        text_box(page, "Heading", (24, 8, 730, 53), label, 27)
        card(page, "Period", (825, 10, 420, 63), "Davr", "Tanlangan davr")
        for i, (label, item) in enumerate((
            ("Oy", ("DimDate", "year_month")), ("Hudud", ("DimRegion", "region")),
            ("Toifa", ("DimProduct", "category")), ("Segment", ("FactSales", "segment")),
        )):
            visual(page, f"Filter{i}", "slicer", (24 + i * 260, 77, 248, 72),
                   {"Values": [item]}, title=label, extras={
                       "syncGroup": {"groupName": f"Retail_{i}", "fieldChanges": True, "filterChanges": True},
                       "objects": {"data": [{"properties": {"mode": literal("Dropdown")}}],
                                   "header": [{"properties": {"show": literal(False)}}]},
                   })
        visual(page, "ClearFilters", "actionButton", (1060, 90, 196, 53), extras={
            "objects": {
                "text": [{"properties": {"show": literal(True), "text": literal("Filtrlarni tozalash"),
                                         "titleText": literal("Filtrlarni tozalash"),
                                         "fontColor": fill(NAVY)}}],
                "fill": [{"properties": {"show": literal(True), "fillColor": fill(LIGHT)}}],
            },
            "visualContainerObjects": {"visualLink": [{"properties": {
                "show": literal(True), "type": literal("ClearAllSlicers"),
            }}]},
        })
        visual(page, "EmptyState", "card", (24, 151, 1228, 40), {"Values": [measure("Holat")]},
               extras={"objects": {"categoryLabels": [{"properties": {"show": literal(False)}}],
                                   "labels": [{"properties": {"fontSize": literal(12), "labelColor": fill(NAVY)}}]}})
    overview, products, discount = PAGES
    for i, name in enumerate(("Tushum", "Foyda", "Marja", "Buyurtmalar", "Dona", "O‘rtacha chek")):
        card(overview, f"KPI{i}", (24 + i * 207, 192, 198, 109), name)
    month = ("DimDate", "year_month")
    chart(overview, "RevenueTrend", "lineChart", (24, 310, 760, 180), month, "Tushum", "Oylik tushum")
    chart(overview, "ProfitTrend", "lineChart", (24, 497, 760, 180), month, "Foyda", "Oylik foyda")
    chart(overview, "RegionMargin", "clusteredBarChart", (798, 310, 458, 367),
          ("DimRegion", "region"), "Marja", "Hududlar marjasi", True)
    text_box(overview, "Coverage", (24, 680, 1228, 36),
             "Manba 2014-01-03 dan 2017-12-30 gacha. Birinchi va oxirgi oy qisman qamralgan.", 10)
    item = ("DimProduct", "Mahsulot")
    chart(products, "TopUnits", "clusteredBarChart", (24, 193, 605, 251), item, "Top 10 dona", "Dona bo‘yicha Top 10", True)
    chart(products, "TopRevenue", "clusteredBarChart", (646, 193, 610, 251), item, "Top 10 tushum", "Tushum bo‘yicha Top 10", True)
    visual(products, "RegionMatrix", "pivotTable", (24, 455, 1232, 244), {
        "Rows": [("DimRegion", "region"), ("DimProduct", "subcategory")],
        "Values": [measure(metric) for metric in ("Tushum", "Foyda", "Marja")],
    }, "Hudud va kichik toifa")
    visual(discount, "DiscountBands", "tableEx", (24, 193, 1232, 175), {
        "Values": [("FactSales", "Chegirma guruhi"), measure("Foyda"), measure("Marja"), measure("Buyurtmalar")],
    }, "Chegirma darajalari", (("FactSales", "Chegirma guruhi"), "Ascending"))
    visual(discount, "Losses", "tableEx", (24, 381, 1232, 318), {
        "Values": [item, measure("Zararli mahsulot tushumi"), measure("Zarar"), measure("Zararli mahsulot marjasi")],
    }, "Jami foydasi manfiy mahsulotlar", (measure("Zarar"), "Ascending"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=HERE.parent / "data/processed")
    parser.add_argument("--output", type=Path, default=HERE)
    args = parser.parse_args()
    ROOT = args.output.resolve()
    model(args.data.resolve())
    report()
