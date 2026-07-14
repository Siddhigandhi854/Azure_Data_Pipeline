import json
from typing import Optional, Tuple, List, Dict, Any
from pydantic import BaseModel, Field, field_validator, ValidationError
import pandas as pd
import config

logger = config.get_logger("data_validation")

# --- Pydantic Data Models ---

class CustomerModel(BaseModel):
    CustomerKey: int = Field(..., description="Unique customer key")
    CustomerAlternateKey: str = Field(..., description="Business ID from source")
    FirstName: str = Field(..., min_length=1)
    LastName: str = Field(..., min_length=1)
    EmailAddress: Optional[str] = Field(default=None)
    YearlyIncome: float = Field(..., ge=0)
    Gender: str = Field(..., min_length=1, max_length=1)

    @field_validator("Gender")
    @classmethod
    def validate_gender(cls, v: str) -> str:
        if v.upper() not in ["M", "F"]:
            raise ValueError("Gender must be 'M' or 'F'")
        return v.upper()

class ProductModel(BaseModel):
    ProductKey: int = Field(..., ge=1)
    ProductAlternateKey: str = Field(..., min_length=1)
    EnglishProductName: str = Field(..., min_length=1)
    StandardCost: float = Field(..., ge=0)
    ListPrice: float = Field(..., ge=0)
    Color: str = Field(default="Unknown")
    ProductCategory: str = Field(..., min_length=1)
    ProductSubcategory: str = Field(..., min_length=1)

    @field_validator("ListPrice")
    @classmethod
    def validate_pricing(cls, v: float, info: Any) -> float:
        # Check standard cost from standard cost if standard cost is present in data
        return v

class EmployeeModel(BaseModel):
    EmployeeKey: int = Field(..., ge=1)
    ParentEmployeeKey: Optional[int] = Field(default=None)
    FirstName: str = Field(..., min_length=1)
    LastName: str = Field(..., min_length=1)
    Title: str = Field(..., min_length=1)
    BaseRate: float = Field(..., ge=0)

class SalesModel(BaseModel):
    SalesOrderNumber: str = Field(..., min_length=1)
    OrderDate: str = Field(..., min_length=10, max_length=10)  # YYYY-MM-DD
    ShipDate: str = Field(..., min_length=10, max_length=10)
    CustomerKey: int = Field(..., ge=1)
    ProductKey: int = Field(..., ge=1)
    SalesTerritoryKey: int = Field(..., ge=1)
    EmployeeKey: int = Field(..., ge=1)
    OrderQuantity: int = Field(..., ge=1)
    UnitPrice: float = Field(..., ge=0)
    DiscountAmount: float = Field(..., ge=0)
    SalesAmount: float = Field(..., ge=0)
    TotalProductCost: float = Field(..., ge=0)
    Freight: float = Field(..., ge=0)
    TaxAmt: float = Field(..., ge=0)

    @field_validator("OrderDate", "ShipDate")
    @classmethod
    def validate_date_format(cls, v: str) -> str:
        try:
            # Verify it is parseable as date
            pd.to_datetime(v, format="%Y-%m-%d")
            return v
        except Exception:
            raise ValueError(f"Date '{v}' must match format YYYY-MM-DD")


# --- Validation Orchestrator Engine ---

class DataValidator:
    """Orchestrates schema and constraint validations across datasets."""
    
    MODEL_MAPPING = {
        "customers": CustomerModel,
        "products": ProductModel,
        "employees": EmployeeModel,
        "sales": SalesModel
    }

    @staticmethod
    def validate_dataframe(df: pd.DataFrame, dataset_type: str) -> Tuple[pd.DataFrame, pd.DataFrame]:
        """
        Validates a Pandas DataFrame against the target Pydantic schema model.
        Returns a tuple: (Valid DataFrame, Corrupted/Rejected DataFrame)
        """
        if dataset_type not in DataValidator.MODEL_MAPPING:
            raise ValueError(f"Unknown dataset type: {dataset_type}")

        model_cls = DataValidator.MODEL_MAPPING[dataset_type]
        logger.info(f"Initiating schema validation on {len(df)} rows of dataset '{dataset_type}'")

        # Convert NaN values to None so Pydantic handles them as optional/missing
        records = df.replace({pd.NA: None, float('nan'): None, 'nan': None, '': None}).to_dict(orient="records")
        
        valid_rows: List[Dict[str, Any]] = []
        corrupted_rows: List[Dict[str, Any]] = []

        for idx, rec in enumerate(records):
            try:
                # Validate record
                validated_model = model_cls(**rec)
                valid_rows.append(validated_model.model_dump())
            except ValidationError as err:
                # Capture errors and store rejection metadata
                err_details = json.loads(err.json())
                err_msg = "; ".join([f"{e['loc'][0]}: {e['msg']}" for e in err_details])
                
                # Copy original row and append validation failure details
                rejected_record = dict(rec)
                rejected_record["validation_error"] = err_msg
                rejected_record["row_number"] = idx + 1
                corrupted_rows.append(rejected_record)
                
                logger.warning(
                    f"Validation Failure in '{dataset_type}' on Row {idx+1}: {err_msg} | Record: {rec}"
                )

        # Convert back to dataframes
        valid_df = pd.DataFrame(valid_rows) if valid_rows else pd.DataFrame(columns=df.columns)
        corrupted_df = pd.DataFrame(corrupted_rows) if corrupted_rows else pd.DataFrame(columns=list(df.columns) + ["validation_error", "row_number"])

        logger.info(
            f"Validation Completed for '{dataset_type}': {len(valid_df)} records validated; {len(corrupted_df)} records rejected."
        )

        return valid_df, corrupted_df
