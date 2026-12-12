"""Merchant Summary Report.

Ingestion & orchestration using Python and business logic using SQLite SQL scripts.
"""

import sqlite3, logging, sys
import pandas as pd
from pathlib import Path

# Static variables for the purpose of this assignment
PROJECT_ROOT = Path(__file__).resolve().parent
OUTPUT_DIR = PROJECT_ROOT / "output"
SQL_DIR = PROJECT_ROOT / "sql"
DATABASE = OUTPUT_DIR / "merchant_assignment.db"
SOURCE_SCHEMA = {
    "transactions": ["transaction_id", "merchant_id", "type", "transaction_date", "loaded_at", "amount_usd", "status", "original_transaction_id"],
    "merchants": ["merchant_id", "merchant_name", "risk_level", "valid_from", "valid_to"],
    "screening_results": ["screening_id", "merchant_id", "result", "checked_at"],
}
SQL_FILES_FOR_CLEANUP = ["merchants_processing.sql", "screening_results_processing.sql", "transactions_processing.sql"]

# logger set up
log_stream_handler = logging.StreamHandler(sys.stdout)
log_formatter = logging.Formatter(
    "%(asctime)s ~ %(levelname)s ~ %(funcName)s ~ %(message)s", datefmt="%Y-%m-%d %H:%M:%S"
)
log_stream_handler.setFormatter(log_formatter)
logger = logging.getLogger("assessment_pipeline")
logger.addHandler(log_stream_handler)
logger.setLevel(logging.DEBUG)


def ingest_csv_file(conn: sqlite3.Connection, file_path: Path, table_name: str, expected_columns: list[str]):
    """
    Function to ingest csv files into SQLite tables.
    """

    if not file_path.is_file():
        logger.exception(f"File not found: {file_path}")
        raise FileNotFoundError

    # Read CSV file
    try:
        df = pd.read_csv(file_path, dtype = str, keep_default_na = False)
    except Exception:
        logger.exception(f"Error reading the csv file: {file_path.name}.")
        raise

    # Validate csv schema with predefined expected columns
    actual = set(df.columns)
    expected = set(expected_columns)

    missing = expected - actual
    unexpected = actual - expected

    if missing or unexpected:
        logger.exception(f"Schema mismatch in {file_path.name}: Missing={sorted(missing)}, Unexpected={sorted(unexpected)}")
        raise

    # Write to DB table
    try:
        df.to_sql(table_name, conn, if_exists="replace", index=False)
        logger.debug(f"{table_name} is loaded.")
    except Exception:
        logger.exception(f"Error writing to the DB table: {table_name}.")
        raise


def execute_sql(conn: sqlite3.Connection, file_path: Path):
    """
    Function to read sql script from a file and execute on SQLite DB.
    """

    # Read SQL script from file
    try:
        with open(file_path, "r", encoding="utf-8") as sql_file:
            sql_script = sql_file.read()
    except FileNotFoundError:
        logger.exception(f"File not found: {file_path}")
        raise

    # Execute SQL scirpt on DB
    try:
        conn.executescript(sql_script)
        logger.debug(f"{file_path.name} is executed.")
    except Exception:
        logger.exception(f"Error executing SQL script: {file_path}.")
        raise


def export_to_csv(conn: sqlite3.Connection, file_path: Path, query: str):
    df = pd.read_sql_query(query, conn)
    df.to_csv(file_path, index=False)
    logger.debug(f"{file_path} is created.")


def main():
    """
    The main function working as an orchestrator for the entire pipeline.
    """

    conn = sqlite3.connect(DATABASE)

    try:
        with conn:
            # Create schema in DB
            execute_sql(conn, SQL_DIR / "schema_creation.sql")

            # Ingest csv files into Raw tables of Bronze layer
            for name, fields in SOURCE_SCHEMA.items():
                ingest_csv_file(conn, PROJECT_ROOT / "source_data" / f"{name}.csv", f"raw_{name}", fields)

            # Clean datasets: Insert clean data in silver layer tables. Isolate records having data issues in audit tables.
            for sql_file in SQL_FILES_FOR_CLEANUP:
                execute_sql(conn, SQL_DIR / f"{sql_file}")

            # Create reporting table with required measures (kind of gold layer)
            execute_sql(conn, SQL_DIR / "merchant_summary.sql")

            # Findings from merchant summary
            # 1) Top 3 merchants with the highest refund percentage
            top_refunds = """select merchant_id, merchant_name, completed_sales_usd, completed_refund_usd,
                                    refund_percentage, relevant_risk_level, latest_screening_result
                               from merchant_summary
                              where refund_percentage is not null
                              order by refund_percentage desc, merchant_id limit 3"""

            export_to_csv(conn, OUTPUT_DIR / "highest_refunds.csv", top_refunds)

            # 2) Merchants having a higher refund percentage with a high risk level or a non-clear screening result
            top_refunds_with_risk = """select merchant_id, merchant_name, refund_percentage, relevant_risk_level, latest_screening_result
                                         from merchant_summary
                                        where relevant_risk_level = 'HIGH'
                                           or latest_screening_result IN ('POSSIBLE_MATCH', 'CONFIRMED_MATCH')
                                        order by refund_percentage DESC, merchant_id"""

            export_to_csv(conn, OUTPUT_DIR / "highest_refunds_with_risk.csv", top_refunds_with_risk)

            # Output important datasets
            # Silver layer & quarantined datasets
            export_to_csv(conn, OUTPUT_DIR / "transactions.csv",
                          """select * from transactions order by transaction_id""")

            export_to_csv(conn, OUTPUT_DIR / "transactions_quarantined.csv",
                          """select * from transactions_quarantined order by transaction_id""")

            export_to_csv(conn, OUTPUT_DIR / "merchants.csv",
                          """select * from merchants order by merchant_id""")

            export_to_csv(conn, OUTPUT_DIR / "screening_results.csv",
                          """select * from screening_results order by screening_id""")

            export_to_csv(conn, OUTPUT_DIR / "screening_results_quarantined.csv",
                          """select * from screening_results_quarantined order by screening_id""")

            # Gold layer
            export_to_csv(conn, OUTPUT_DIR / "merchant_summary.csv",
                          """select * from merchant_summary order by merchant_id""")

    finally:
        conn.close()


if __name__ == "__main__":
    main()
