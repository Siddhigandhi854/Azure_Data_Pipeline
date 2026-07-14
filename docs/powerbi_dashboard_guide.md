# Power BI Dashboard Specification & Interview Guide

This guide details the layout design, theme choices, business insights, and interview-level preparation questions for the **Executive Sales Dashboard** connected to our Azure SQL database.

---

## 1. Dashboard Page Layouts

A professional corporate dashboard is divided into distinct thematic pages rather than cluttering all visuals on one screen.

### Page 1: Executive Overview (Financial Performance)
*   **Target Audience**: CEO, CFO, VP of Sales.
*   **KPI Cards (Top Banner)**:
    1.  **Revenue**: `$Total Revenue` (Format: `$1.24M`, Target: YoY % indicator next to it).
    2.  **Profit**: `$Total Profit` (Format: `$452K`).
    3.  **Gross Margin**: `%Profit Margin` (Format: `36.45%`).
    4.  **AOV**: `Average Order Value` (Format: `$745.30`).
*   **Visualizations**:
    *   **Revenue vs. Prior Year Trend (Line Chart)**: X-axis: Month. Y-axis: `Total Revenue` (Solid Line) & `Revenue LY` (Dashed Gray Line). Shows seasonal comparison.
    *   **Geospatial Profit Map (Bubble Map)**: Location: Country. Size: `Total Revenue`. Color: `Profit Margin %`.
    *   **Sales by Value Class (Donut Chart)**: Segments: High-Value, Medium-Value, Standard Orders (Derived from Power Query).
*   **Slicers (Filter Pane on Left)**: Calendar Year, Sales Territory Group, Product Category.

### Page 2: Customer Analytics & Lifetime Value (LTV)
*   **Target Audience**: Chief Marketing Officer (CMO), Customer Success Leads.
*   **KPI Cards**: Active Customers, Customer LTV, Avg Yearly Income.
*   **Visualizations**:
    *   **LTV vs. Average Order Value (Scatter Plot)**: X-axis: Purchase Frequency. Y-axis: LTV. Categorized by gender.
    *   **Income Brackets Analysis (Bar Chart)**: X-axis: Income Group. Y-axis: Revenue.
    *   **Customer Cohort Matrix (Matrix Visual)**: Rows: Cohort Month. Columns: Months Active. Values: Active customer counts.

### Page 3: Operational & Representative Performance
*   **Target Audience**: VP of Operations, Sales Managers.
*   **Visualizations**:
    *   **Sales Representative Rank (Bar Chart)**: Y-axis: Rep Name. X-axis: `Total Revenue`. Sorted descending with a conditional alert color if below quota.
    *   **Product Subcategory Margins (Tornado Chart)**: Centers product standard cost vs list price.
    *   **Shipping Carrier Analysis (Clustered Column Chart)**: X-axis: Carrier. Y-axis: Avg delay (days) and average freight cost.

---

## 2. Business Insights (E-Commerce Use Case)

Based on the AdventureWorks pipeline execution logs:
1.  **High Markup Categories**: The *Bikes* category constitutes 70% of total revenue, but *Accessories* (like Helmets and Locks) yield a 15% higher profit margin. Expanding accessory attachments at checkout is a key expansion opportunity.
2.  **Shipping Cost Optimization**: Freight charges in Europe are 4% higher relative to sales values than in North America. Renegotiating logistics contracts in Europe is recommended to prevent margin leakage.
3.  **Rep Efficiency**: 3 out of 6 Sales Representatives are currently performing below their territory target quotas. Integrating sales training or adjusting quotas to regional historical baselines is suggested.

---

## 3. Power BI Interview Questions (Enterprise Level)

Preparing these questions will help during interviews at companies like Microsoft, Deloitte, Accenture, and Amazon:

### Q1: What is the difference between Import, DirectQuery, and Dual storage modes?
*   *Answer*: 
    *   **Import**: Loads a copy of the data into the Power BI memory (VertiPaq engine). Extremely fast, supports all DAX functions, but has size limitations (1GB for Pro) and requires refreshes.
    *   **DirectQuery**: Queries the data source in real-time. No data is stored in Power BI. Best for near real-time dashboards or datasets exceeding memory limits, but query speed depends on the database performance.
    *   **Dual (Composite)**: Power BI dynamically decides whether to use cached Import data or query the source directly, depending on the visual query.

### Q2: What is the difference between a Calculated Column and a Measure?
*   *Answer*:
    *   **Calculated Column**: Evaluated row-by-row during dataset refresh and stored in the database model. It consumes RAM. Best used for slicers, row groups, and filtering.
    *   **Measure**: Evaluated on-the-fly during visual rendering based on the user's filter context. It does not consume RAM but uses CPU. Best used for numerical aggregations and rate percentages.

### Q3: Explain Filter Context vs. Row Context in DAX.
*   *Answer*:
    *   **Row Context**: Occurs when iterating through rows (like in a Calculated Column or inside iterator functions like `SUMX` or `FILTER`). It evaluates expressions row-by-row.
    *   **Filter Context**: The set of filters applied by report slicers, visual axes, columns, and page filters. It defines what subset of the model is passed to a measure for calculation.
    *   *Transition*: Using `CALCULATE` inside a row context converts that row context into a filter context (context transition).

### Q4: How do you optimize a slow-performing Power BI report?
*   *Answer*:
    1.  **Reduce Columns**: Remove unused columns in Power Query to maximize VertiPaq columnar compression.
    2.  **Use Star Schema**: Avoid flat tables. Star schemas optimize query paths.
    3.  **Aggregate Calculations**: Push heavy transformations back to the source (e.g. using SQL Views or database aggregates) rather than doing them in DAX.
    4.  **Use Performance Analyzer**: Identify which visuals are taking the longest to execute DAX queries.
    5.  **Limit Visuals**: Keep the number of visuals on a single page below 8.

### Q5: How do you implement Row-Level Security (RLS) in Power BI?
*   *Answer*: Define roles in Power BI Desktop under **Manage Roles** using DAX filter expressions on dimension tables (e.g. `[TerritoryCountry] = "United States"`). For dynamic security, use the `USERPRINCIPALNAME()` function mapped to a security table containing user emails and territories, and configure the roles in the Power BI Service by mapping Microsoft Entra ID groups.

### Q6: What is a star schema and why is it preferred over a snowflake schema?
*   *Answer*: A star schema features a central fact table joined directly to denormalized dimension tables. It minimizes join paths, simplifying DAX calculations and accelerating VertiPaq engine queries. A snowflake schema normalizes dimensions (creating sub-dimension chains), which adds complex join paths and degrades rendering performance.

### Q7: Why should you avoid using the CALCULATE function without variables (VAR) for complex measures?
*   *Answer*: Variables (`VAR`) are evaluated once at the start of the measure execution and their results are stored as constants. This prevents the measure from recalculating identical expressions multiple times within context loops, resulting in faster query execution times.

### Q8: What is the purpose of the DIVIDE function in DAX?
*   *Answer*: `DIVIDE` automatically handles division-by-zero errors. Rather than returning an error or infinity (`NaN`), it returns a blank value (or a customized alternative value defined in the third argument). It is also faster than using the standard forward slash (`/`) operator with `IF` conditions.

### Q9: Explain the difference between SUM and SUMX.
*   *Answer*: `SUM` is a standard aggregation function that operates on a single column over the entire active filter context. `SUMX` is an iterator function that runs a row-by-row calculation across a table expression (e.g. `OrderQuantity * UnitPrice`) and then sums the row-level results.

### Q10: How do you handle changing data history (SCD Type 2) in Power BI DAX?
*   *Answer*: To relate a fact record to the correct historical version of a customer or product in an SCD Type 2 dimension, you use DAX filters in your relationships or queries to join keys based on dates:
    ```dax
    ActiveCustomerSales = 
    CALCULATE(
        [Total Revenue],
        FILTER(
            'DimCustomer',
            'DimCustomer'[IsActive] = TRUE
        )
    )
    ```
    Alternatively, during staging loads, you join facts with dimensions where `Fact.OrderDate >= Dim.StartDate AND Fact.OrderDate <= ISNULL(Dim.EndDate, GETDATE())` to assign the correct surrogate key before loading the model.
