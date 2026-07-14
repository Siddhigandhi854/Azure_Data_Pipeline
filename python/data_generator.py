import csv
import random
from datetime import datetime, timedelta
from faker import Faker
import config

logger = config.get_logger("data_generator")
fake = Faker()
Faker.seed(42)
random.seed(42)

def generate_territories():
    """Generates DimSalesTerritory lookup data."""
    logger.info("Generating Sales Territory data...")
    territories = [
        {"SalesTerritoryKey": 1, "SalesTerritoryRegion": "Northwest", "SalesTerritoryCountry": "United States", "SalesTerritoryGroup": "North America"},
        {"SalesTerritoryKey": 2, "SalesTerritoryRegion": "Southwest", "SalesTerritoryCountry": "United States", "SalesTerritoryGroup": "North America"},
        {"SalesTerritoryKey": 3, "SalesTerritoryRegion": "Canada", "SalesTerritoryCountry": "Canada", "SalesTerritoryGroup": "North America"},
        {"SalesTerritoryKey": 4, "SalesTerritoryRegion": "France", "SalesTerritoryCountry": "France", "SalesTerritoryGroup": "Europe"},
        {"SalesTerritoryKey": 5, "SalesTerritoryRegion": "Germany", "SalesTerritoryCountry": "Germany", "SalesTerritoryGroup": "Europe"}
    ]
    
    file_path = config.RAW_DATA_DIR / "territories.csv"
    with open(file_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=territories[0].keys())
        writer.writeheader()
        writer.writerows(territories)
    logger.info(f"Territories saved to {file_path}")
    return territories

def generate_products():
    """Generates DimProduct lookup data."""
    logger.info("Generating Product data...")
    categories = ["Bikes", "Components", "Clothing", "Accessories"]
    subcategories = {
        "Bikes": ["Mountain Bikes", "Road Bikes", "Touring Bikes"],
        "Components": ["Handlebars", "Pedals", "Saddles"],
        "Clothing": ["Jerseys", "Shorts", "Socks"],
        "Accessories": ["Helmets", "Bottles", "Locks"]
    }
    
    products = []
    product_key = 1
    for category, subs in subcategories.items():
        for sub in subs:
            for i in range(1, 5):  # 4 products per subcategory
                standard_cost = round(random.uniform(5.00, 1200.00), 2)
                list_price = round(standard_cost * random.uniform(1.3, 1.8), 2)
                products.append({
                    "ProductKey": product_key,
                    "ProductAlternateKey": f"PROD-SUB-{product_key:03d}",
                    "EnglishProductName": f"AdventureWorks {sub[:-1] if sub.endswith('s') else sub} {i}",
                    "StandardCost": standard_cost,
                    "ListPrice": list_price,
                    "Color": random.choice(["Black", "Red", "Blue", "Silver", "Yellow", "Multi"]),
                    "ProductCategory": category,
                    "ProductSubcategory": sub
                })
                product_key += 1
                
    file_path = config.RAW_DATA_DIR / "products.csv"
    with open(file_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=products[0].keys())
        writer.writeheader()
        writer.writerows(products)
    logger.info(f"Products saved to {file_path}")
    return products

def generate_employees():
    """Generates DimEmployee lookup data."""
    logger.info("Generating Employee data...")
    employees = []
    
    # Manager
    employees.append({
        "EmployeeKey": 1,
        "ParentEmployeeKey": "",  # Top Level
        "FirstName": "Ken",
        "LastName": "Sánchez",
        "Title": "Chief Executive Officer",
        "BaseRate": 125.00
    })
    # Sales Manager
    employees.append({
        "EmployeeKey": 2,
        "ParentEmployeeKey": 1,
        "FirstName": "Amy",
        "LastName": "Alberts",
        "Title": "European Sales Manager",
        "BaseRate": 65.00
    })
    employees.append({
        "EmployeeKey": 3,
        "ParentEmployeeKey": 1,
        "FirstName": "Stephen",
        "LastName": "Jiang",
        "Title": "North American Sales Manager",
        "BaseRate": 68.00
    })
    
    # Sales Reps
    names = [("Michael", "Blythe"), ("Jillian", "Carson"), ("Ranjit", "Varkey"), ("Jose", "Saraiva"), ("Pamela", "Ansman-Wolfe"), ("Tsubasa", "Sato")]
    for idx, (first, last) in enumerate(names, start=4):
        employees.append({
            "EmployeeKey": idx,
            "ParentEmployeeKey": random.choice([2, 3]),
            "FirstName": first,
            "LastName": last,
            "Title": "Sales Representative",
            "BaseRate": round(random.uniform(22.00, 35.00), 2)
        })
        
    file_path = config.RAW_DATA_DIR / "employees.csv"
    with open(file_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=employees[0].keys())
        writer.writeheader()
        writer.writerows(employees)
    logger.info(f"Employees saved to {file_path}")
    return employees

def generate_customers(count=150):
    """Generates DimCustomer database."""
    logger.info(f"Generating {count} Customer records...")
    customers = []
    for i in range(1, count + 1):
        customers.append({
            "CustomerKey": i,
            "CustomerAlternateKey": f"AW{i:08d}",
            "FirstName": fake.first_name(),
            "LastName": fake.last_name(),
            "EmailAddress": fake.email(),
            "YearlyIncome": round(random.uniform(20000.00, 150000.00), 2),
            "Gender": random.choice(["M", "F"])
        })
        
    # Introduce a few duplicate customer keys to simulate raw system dirtiness
    for i in range(5):
        dup = random.choice(customers).copy()
        customers.append(dup)
        
    # Introduce some missing/null fields
    for _ in range(5):
        random.choice(customers)["EmailAddress"] = ""
        
    file_path = config.RAW_DATA_DIR / "customers.csv"
    with open(file_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=customers[0].keys())
        writer.writeheader()
        writer.writerows(customers)
    logger.info(f"Customers saved to {file_path}")
    return customers

def generate_sales(customers, products, territories, employees, count=1200):
    """Generates FactInternetSales records."""
    logger.info(f"Generating {count} Sales transaction records...")
    sales = []
    
    start_date = datetime(2026, 1, 1)
    
    cust_keys = [c["CustomerKey"] for c in customers]
    prod_keys = [p["ProductKey"] for p in products]
    prod_cost_map = {p["ProductKey"]: p["StandardCost"] for p in products}
    prod_price_map = {p["ProductKey"]: p["ListPrice"] for p in products}
    terr_keys = [t["SalesTerritoryKey"] for t in territories]
    emp_keys = [e["EmployeeKey"] for e in employees if e["Title"] == "Sales Representative"]
    
    for i in range(1, count + 1):
        prod_key = random.choice(prod_keys)
        order_qty = random.randint(1, 5)
        unit_price = prod_price_map[prod_key]
        std_cost = prod_cost_map[prod_key]
        
        # Calculate pricing details
        sales_amount = round(order_qty * unit_price, 2)
        total_product_cost = round(order_qty * std_cost, 2)
        discount = round(sales_amount * random.choice([0.0, 0.05, 0.1, 0.15]), 2)
        net_sales = sales_amount - discount
        
        # Freight is typically 2.5% of net sales
        freight = round(net_sales * 0.025, 2)
        tax = round(net_sales * 0.08, 2)
        
        order_date = start_date + timedelta(days=random.randint(0, 180))
        ship_date = order_date + timedelta(days=random.randint(1, 5))
        
        sales.append({
            "SalesOrderNumber": f"SO{i:05d}",
            "OrderDate": order_date.strftime("%Y-%m-%d"),
            "ShipDate": ship_date.strftime("%Y-%m-%d"),
            "CustomerKey": random.choice(cust_keys),
            "ProductKey": prod_key,
            "SalesTerritoryKey": random.choice(terr_keys),
            "EmployeeKey": random.choice(emp_keys),
            "OrderQuantity": order_qty,
            "UnitPrice": unit_price,
            "DiscountAmount": discount,
            "SalesAmount": sales_amount,
            "TotalProductCost": total_product_cost,
            "Freight": freight,
            "TaxAmt": tax
        })
        
    # Introduce some raw dirty entries:
    # 1. Invalid ProductKey (for referential integrity test)
    for _ in range(3):
        sales.append({
            "SalesOrderNumber": f"SO_ERR_{random.randint(9000, 9999)}",
            "OrderDate": "2026-03-15",
            "ShipDate": "2026-03-18",
            "CustomerKey": random.choice(cust_keys),
            "ProductKey": 99999,  # Non-existent Product Key
            "SalesTerritoryKey": random.choice(terr_keys),
            "EmployeeKey": random.choice(emp_keys),
            "OrderQuantity": 1,
            "UnitPrice": 99.99,
            "DiscountAmount": 0.0,
            "SalesAmount": 99.99,
            "TotalProductCost": 50.0,
            "Freight": 2.50,
            "TaxAmt": 8.0
        })
        
    file_path = config.RAW_DATA_DIR / "sales.csv"
    with open(file_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=sales[0].keys())
        writer.writeheader()
        writer.writerows(sales)
    logger.info(f"Sales saved to {file_path}")
    return sales

def main():
    logger.info("Initializing raw data generator process...")
    territories = generate_territories()
    products = generate_products()
    employees = generate_employees()
    customers = generate_customers()
    generate_sales(customers, products, territories, employees)
    logger.info("Data generation completed successfully!")

if __name__ == "__main__":
    main()
