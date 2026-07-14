# GitHub Enterprise Repository Setup & Best Practices Guide

This document outlines the recommendations and setup guides for publishing the **Azure Data Pipeline** project to GitHub as a professional, enterprise-grade portfolio project.

---

## 1. Repository Metadata

### Repository Description
> "Enterprise-grade End-to-End Azure Data Pipeline implementing Medallion Architecture on ADLS Gen2. Features Python Pydantic validation, ADF lookup/watermark orchestrations, Azure SQL Serverless serving, and an Executive Power BI dashboard."

### Repository Topics (Tags)
Configure these tags on your GitHub repository settings to maximize recruiter discoverability:
`azure-data-factory` | `azure-sql-database` | `data-lakehouse` | `medallion-architecture` | `pyspark` | `pydantic` | `dax` | `star-schema` | `data-engineering` | `powerbi` | `etl-pipelines`

---

## 2. Enterprise Branch Protection Rules

In production environments, direct commits to main integration branches are blocked. Apply these rules under **Settings > Branches > Add rule**:

### Branch Rule: `main`
*   **Require a pull request before merging**: Enabled.
*   **Require approvals**: Enabled (set to `1` approval).
*   **Require status checks to pass before merging**: Enabled (once CI/CD is added, require validation tests to pass).
*   **Require signed commits**: Enabled (enforces cryptographic verification of commit identity).
*   **Do not allow bypassing the above settings**: Enabled (prevents admins from overriding gates).

### Branch Rule: `develop`
*   **Require a pull request before merging**: Enabled.
*   **Require approvals**: Enabled (set to `1` approval).

---

## 3. GitHub Secrets Management

All environment configurations and secrets are mapped as **Actions Secrets** rather than checking them into Git.

Go to **Settings > Secrets and variables > Actions > New repository secret**:
*   `AZURE_STORAGE_CONNECTION_STRING`: Stores the storage account SAS connection.
*   `AZURE_CREDENTIALS`: Contains the Azure Service Principal credentials (JSON format) used for IaC deployments.
*   `SQL_ADMIN_PASSWORD`: Stores database master admin credentials.

---

## 4. Establishing a Professional Commit History

To make your repository look like a long-running, active enterprise codebase, use **Conventional Commit messages** to represent development iterations. 

Below is the list of Git commands you can execute sequentially to establish a clean, professional commit log in your portfolio:

```bash
# Initialize git in workspace
git init

# Commit 1: Initial folder structure and gitignore
git add .gitignore LICENSE
git commit -m "chore: initialize project workspace and license"

# Commit 2: Database schema definitions
git add sql/create_database.sql sql/create_tables.sql
git commit -m "feat(sql): design star schema and initialize DDL tables"

# Commit 3: Stored procedures and views
git add sql/stored_procedures.sql sql/views.sql
git commit -m "feat(sql): implement SCD Type 2 merges and PBI views"

# Commit 4: Python configuration and generator modules
git add python/requirements.txt python/config.py python/data_generator.py
git commit -m "feat(python): implement mock e-commerce transactions generator"

# Commit 5: Python validation engine
git add python/data_validation.py python/etl_pipeline.py
git commit -m "feat(python): implement Pydantic schema validation pipeline"

# Commit 6: Azure Data Factory pipeline configuration
git add azure/data_factory/
git commit -m "feat(adf): create watermark-based delta copy JSON pipelines"

# Commit 7: Power BI assets
git add powerbi/
git commit -m "feat(pbi): configure dax calculations and custom visual theme"

# Commit 8: Documentation and guides
git add README.md docs/
git commit -m "docs: compile end-to-end architecture documentation"
```

Running these commands creates a commit log that mirrors professional software engineering practices.
