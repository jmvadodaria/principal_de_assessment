
# Merchant Summary Report

## Setup & Execution Instructions

### Prerequisites
- Python 3.11 or later
- pip (Python package manager)

### Installation

1. Create and activate a virtual environment (recommended).

   **Windows:**
   ```bash
   python -m venv .venv
   .venv\Scripts\activate
   ```

   **Linux/macOS:**
   ```bash
   python3 -m venv .venv
   source .venv/bin/activate
   ```

2. Install the required dependency:

   ```bash
   pip install pandas
   ```

### Execution

Run the assessment pipeline from the project root directory:

```bash
python main.py
```

The pipeline ingests CSV files into SQLite, performs SQL-based data processing, and exports the results to CSV.

### Dependencies

- **pandas:** CSV ingestion and result export.
- **sqlite3:** SQLite database operations (included with Python).

## Data design

| Layer | SQLite table/view | Grain |
|---|---|---|
| Raw | `raw_transactions`, `raw_merchants`, `raw_screening_results` | One source row, including duplicates |
| Silver | `transactions` | One chosen valid version of each transaction ID |
| Silver | `merchants` | One merchant and risk effective period (SCD2) |
| Silver | `screening_results` | One valid screening check, all checks preserved |
| Gold | `merchant_summary` | One merchant |
| Audit | `transactions_quarantined`, `merchants_quarantined`, `screening_results_quarantined` | One set-aside source row + quarantine reason |

**Processing separation:** Python handles CSV reading, bulk insertion, SQL-script execution, output formatting and checks; **SQLite set-based SQL** handles deduplication, validation, conditional aggregations and screening selection. The SQLs are organized under `sql/` folder.

Outputs: `merchant_assignment.db`, `transactions.csv`, `transactions_quarantined.csv`, `merchants.csv`, `screening_results.csv`, `screening_results_quarantined.csv`, `merchant_summary.csv`, `run_summary.md`, `highest_refunds.csv` & `highest_refunds_with_risk.csv`.

## Main design choices
1. **Corrections and duplicates:** Deduplicate transaction IDs by most recent `loaded_at`. It takes care of both exact duplicates and the newly updated version of the same transction ID.
2. **Late data:** `transaction_date` is when an event occured and `loaded_at` is when it arrived for load. `R005` occurred **2026-01-26** and arrived **2026-03-02**, so its completed $300 refund is included in the report ran currently (after Jan-2026) .
3. **Merchant risk:** Join each transaction to its merchant risk **effective on `transaction_date`**, using **inclusive** `valid_to`. `M104` was MEDIUM in 2024 and HIGH from 2025; the 2026 transactions map to HIGH.
4. **Screening:** Keep valid screening history; the latest `checked_at` per merchant is shown in Gold. `M105` is `CLEAR` after a previous `POSSIBLE_MATCH`. Unknown-merchant screening `S010` is set aside.
5. **Report as-of:** Use **2026-03-02**, the latest observed data-arrival in transactions file. The report is not a point-in-time replay of what was known on an earlier ingestion date.
6. **Auditing:** Store every original CSV field in raw tables. `run_summary.md` reconciles source = kept + exceptions for each entity.
7. **Python & SQLite** Python is used mainly for csv ingestion and pipeline orchestration in an idempotent manner.
8. **panda** Used pandas external library for bulk data load convenience over row-by-row load using built-in csv library.

## Source-data verification

| Input | Read | Kept | Set aside |
|---|---:|---:|---:|
| Transactions | 42 | 36 | 6: one exact duplicate, one superseded version, four invalid |
| Merchant risk periods | 9 | 9 | 0 |
| Screening checks | 10 | 9 | 1: unknown merchant |

The primary exceptions are `X001` (invalid amount), `X002` (missing merchant ID), `X003` (unrecognized transaction type), `X004` (unknown merchant), plus `S010` (unknown merchant screening).

## Business questions and scope assumptions

- Can the transactions with invalid amounts be considered with 0 amount?
- Is the transaction with missing merchant ID valid? If so, how can we get the missing merchant ID to re-process the transaction?
- Is "REVERSAL?" (trx id: X003) a new category of trx type? Can it be considered kind of a REFUND transaction? If so, there should also be an original transaction id for it which is missing.
- Is merchant "M999" a valid merchant and somehow missing in the master merchants dataset (late arriving dimension)? Do we need to consider it that way or should it be ignored?


## How it would scale for 30-minutes arrivals

To scale this for real production system...
- We can use cloud object storage for source ingestion with high water mark based source data extraction based on loaded_at date.
- We can use PySpark or Spark SQL to convert SQLite SQL based logic and use Apache Iceberg/Delta lake format for tables.
- We can merge late arriving Refund transactions and corrections idempotently by transaction ID and latest version (based on loaded_at date).
- WE can add orchestration, quality checks, observability and replay handling. Keep the *same logical grains, validation rules and audit model*.

## Note on AI Usage:

Used AI for below activities and help.
1) Generated portion of this README.md to get good format and documentation.
2) Generated SQLite SQL schema file based on table structure I provided to the AI.
3) Used AI to get syntanctial, implementation & debugging help for SQLite specific SQL scripts.
