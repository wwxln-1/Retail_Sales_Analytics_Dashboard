let
    InputPath = "__CSV_PATH__",
    Raw = Csv.Document(File.Contents(InputPath), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Raw, [PromoteAllScalars=true]),
    Selected = Table.SelectColumns(Headers, {"order_id", "order_date", "year_month", "region", "category", "segment", "sales", "profit", "quantity"}),
    Typed = Table.TransformColumnTypes(Selected, {
        {"order_id", type text}, {"order_date", type date}, {"year_month", type text},
        {"region", type text}, {"category", type text}, {"segment", type text},
        {"sales", Currency.Type}, {"profit", Currency.Type}, {"quantity", Int64.Type}
    }, "en-US")
in
    Typed
