# Contributing to Azure Data Pipeline

Thank you for your interest in contributing to the End-to-End Azure Data Pipeline project! To maintain code quality and architectural integrity, please read and follow these contribution guidelines.

---

## 1. Code of Conduct
By participating in this project, you agree to abide by our [Code of Conduct](CODE_OF_CONDUCT.md). Please report any violations or unacceptable behavior to the repository administrators.

---

## 2. Development Workflow (Git Branch Strategy)
We follow a standard Git Flow branching model:
*   `main`: Represents production-ready, validated code. Direct commits to `main` are disabled.
*   `develop`: The integration branch for new features and updates. All features branch off from here and target it via PR.
*   `feature/your-feature-name`: Branch off of `develop` to implement your additions.
*   `hotfix/bug-name`: Branch off of `main` to address critical production issues.

### Workflow Steps
1.  Fork the repository and clone it locally.
2.  Create a feature branch from the `develop` branch:
    ```bash
    git checkout develop
    git pull origin develop
    git checkout -b feature/my-new-feature
    ```
3.  Implement changes, add tests, and verify execution locally.
4.  Commit your changes using **Conventional Commit** guidelines.
5.  Push to your fork and submit a Pull Request to the parent repository targeting the `develop` branch.

---

## 3. Commit Message Standards (Conventional Commits)
We enforce the [Conventional Commits specification](https://www.conventionalcommits.org/). Commit messages must follow this structure:
```text
<type>(<scope>): <description>

[Optional body detailing rationale]
```

### Approved Types
*   `feat`: A new feature (e.g., `feat(spark): add delta lake support to silver layer`).
*   `fix`: A bug fix (e.g., `fix(validation): correct customer email null checks`).
*   `docs`: Documentation-only updates (e.g., `docs(readme): update setup guidelines`).
*   `style`: Code formatting changes (e.g., spaces, semi-colons, line wraps - no logic changes).
*   `refactor`: Code rewrite that neither fixes a bug nor adds a feature.
*   `chore`: Tooling, configs, dependency updates (e.g., `chore(requirements): upgrade pandas`).

---

## 4. Coding Standards & Styles

### Python
*   Adhere to **PEP 8** style guidelines.
*   Use `black` for formatting and `flake8` for linting.
*   Document all new modules, classes, and methods with descriptive docstrings.

### SQL / T-SQL
*   Write all SQL keywords in **UPPERCASE** (e.g., `SELECT`, `FROM`, `WHERE`).
*   Enforce schema prefixes on all objects (`dw.DimCustomer`, `staging.StgSales`).
*   Verify indexes are defined on all foreign keys inside fact tables to maximize join speeds.

---

## 5. Submitting a Pull Request
*   Ensure your branch is up-to-date with `develop`.
*   Fill out the provided [Pull Request Template](.github/pull_request_template.md).
*   Attach screenshots or execution log dumps verifying successful execution of `etl_pipeline.py`.
*   All code changes must receive at least one review approval from the core maintainer team before merging.
