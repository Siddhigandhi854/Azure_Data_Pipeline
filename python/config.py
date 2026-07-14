import os
import logging
from pathlib import Path
from dotenv import load_dotenv

# Load environment variables from .env file if it exists
load_dotenv()

# Root directory of the project
BASE_DIR = Path(__file__).resolve().parent.parent

# Dataset directory paths
DATASET_DIR = BASE_DIR / "dataset"
RAW_DATA_DIR = DATASET_DIR / "raw"
BRONZE_DATA_DIR = DATASET_DIR / "bronze"
SILVER_DATA_DIR = DATASET_DIR / "silver"
GOLD_DATA_DIR = DATASET_DIR / "gold"

# Ensure directories exist
for directory in [DATASET_DIR, RAW_DATA_DIR, BRONZE_DATA_DIR, SILVER_DATA_DIR, GOLD_DATA_DIR]:
    directory.mkdir(parents=True, exist_ok=True)

# Azure Storage Configurations
AZURE_STORAGE_CONNECTION_STRING = os.getenv("AZURE_STORAGE_CONNECTION_STRING", "")
AZURE_BRONZE_CONTAINER = os.getenv("AZURE_BRONZE_CONTAINER", "bronze-raw")
AZURE_SILVER_CONTAINER = os.getenv("AZURE_SILVER_CONTAINER", "silver-cleaned")
AZURE_GOLD_CONTAINER = os.getenv("AZURE_GOLD_CONTAINER", "gold-curated")

# Structured Logging Configuration
LOG_FORMAT = "%(asctime)s | %(levelname)s | %(name)s | %(message)s"
LOG_LEVEL = os.getenv("LOG_LEVEL", "INFO").upper()

logging.basicConfig(
    level=getattr(logging, LOG_LEVEL, logging.INFO),
    format=LOG_FORMAT,
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler(BASE_DIR / "docs" / "etl_pipeline.log", encoding="utf-8")
    ]
)

def get_logger(name: str) -> logging.Logger:
    """Returns a configured logger instance."""
    return logging.getLogger(name)
