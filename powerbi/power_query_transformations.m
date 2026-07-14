// ============================================================================
// Power Query M Scripts: power_query_transformations.m
// Description: Dynamic connection scripts and formatting procedures.
// ============================================================================

// 1. Connection Parameters (Defined as Power Query Parameters)
// Parameter: ServerName (Type: Text) -> "sqlserver-data-pipeline.database.windows.net"
// Parameter: DatabaseName (Type: Text) -> "Azure_Data_Pipeline"

// 2. Query: FactInternetSales (Importing from Azure SQL View)
let
    Source = Sql.Database(ServerName, DatabaseName),
    dw_v_InternetSalesDetail = Source{[Schema="dw",Item="v_InternetSalesDetail"]}[Data],
    
    // Cast strict data types to optimize compression
    #"Changed Type" = Table.TransformColumnTypes(dw_v_InternetSalesDetail,{
        {"SalesOrderNumber", type text}, 
        {"OrderDate", type date}, 
        {"OrderYear", Int64.Type}, 
        {"OrderQuarter", Int64.Type}, 
        {"ShipDate", type date}, 
        {"CustomerID", type text}, 
        {"CustomerFullName", type text}, 
        {"CustomerEmail", type text}, 
        {"CustomerYearlyIncome", type number}, 
        {"CustomerGender", type text}, 
        {"ProductSKU", type text}, 
        {"ProductName", type text}, 
        {"ProductCategory", type text}, 
        {"ProductSubcategory", type text}, 
        {"TerritoryRegion", type text}, 
        {"TerritoryCountry", type text}, 
        {"TerritoryGroup", type text}, 
        {"SalesRepName", type text}, 
        {"SalesRepTitle", type text}, 
        {"OrderQuantity", Int64.Type}, 
        {"UnitPrice", type number}, 
        {"DiscountAmount", type number}, 
        {"Revenue", type number}, 
        {"StandardCost", type number}, 
        {"Freight", type number}, 
        {"TaxAmount", type number}, 
        {"GrossProfit", type number}, 
        {"UnitProfit", type number}
    }),
    
    // Add custom categorization for Order Value Class (Example Transformation)
    #"Added OrderClass" = Table.AddColumn(#"Changed Type", "OrderValueClass", each 
        if [Revenue] >= 1000 then "High-Value Order (>= $1k)" 
        else if [Revenue] >= 250 then "Medium-Value Order ($250-$1k)" 
        else "Standard Order (< $250)", 
        type text
    )
in
    #"Added OrderClass"


// 3. Query: DimDate (Direct Connection for Calendar Table)
let
    Source = Sql.Database(ServerName, DatabaseName),
    dw_DimDate = Source{[Schema="dw",Item="DimDate"]}[Data],
    #"Changed Type" = Table.TransformColumnTypes(dw_DimDate,{
        {"DateKey", Int64.Type}, 
        {"FullDate", type date}, 
        {"DayOfWeekNumber", Int64.Type}, 
        {"DayOfWeekName", type text}, 
        {"DayOfMonth", Int64.Type}, 
        {"DayOfYear", Int64.Type}, 
        {"WeekOfYear", Int64.Type}, 
        {"MonthName", type text}, 
        {"MonthNumber", Int64.Type}, 
        {"Quarter", Int64.Type}, 
        {"Year", Int64.Type}
    }),
    
    // Add fiscal calendar mappings
    #"Added FiscalYear" = Table.AddColumn(#"Changed Type", "FiscalYear", each "FY" & Text.End(Text.From([Year]), 2), type text)
in
    #"Added FiscalYear"
