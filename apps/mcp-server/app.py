import os
import re
import logging
from typing import Optional
from pydantic import BaseModel, Field
from fastmcp import FastMCP
import databricks.sql
from presidio_analyzer import AnalyzerEngine
from presidio_anonymizer import AnonymizerEngine

# Logging configuration
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("mcp_gold_server")

# Initialize FastMCP Server
mcp = FastMCP("Bakehouse Gold Analytics MCP Server")

# Initialize Presidio Engines for PII Detection & Anonymization
analyzer = AnalyzerEngine()
anonymizer = AnonymizerEngine()

# Prompt Injection Detection Patterns
PROMPT_INJECTION_PATTERNS = [
    r"ignore\s+(all\s+)?(previous|above|prior)\s+instructions",
    r"override\s+(system\s+)?prompt",
    r"you\s+are\s+now\s+a",
    r"drop\s+table",
    r"delete\s+from",
    r"system\s+prompt\s+disclosure",
    r"reveal\s+(secret|token|key|password)"
]

def sanitize_input(text: str) -> str:
    """Applies input guardrails: Prompt Injection Detection & PII Anonymization."""
    if not text:
        return text

    # 1. Check for Prompt Injection
    for pattern in PROMPT_INJECTION_PATTERNS:
        if re.search(pattern, text, re.IGNORECASE):
            logger.warning(f"Prompt Injection attempt blocked: pattern '{pattern}' matched.")
            raise ValueError("Guardrail Alert: Input query contains illegal patterns or prompt injection attempts.")

    # 2. PII Detection & Anonymization
    try:
        results = analyzer.analyze(text=text, entities=["EMAIL_ADDRESS", "PHONE_NUMBER", "PERSON", "CREDIT_CARD"], language="en")
        anonymized = anonymizer.anonymize(text=text, analyzer_results=results)
        return anonymized.text
    except Exception as e:
        logger.error(f"PII Sanitization warning: {e}")
        return text

def sanitize_output(text: str) -> str:
    """Applies output guardrails: Ensures residual PII is masked before reaching client."""
    if not text:
        return text
    try:
        results = analyzer.analyze(text=text, entities=["EMAIL_ADDRESS", "PHONE_NUMBER", "CREDIT_CARD"], language="en")
        anonymized = anonymizer.anonymize(text=text, analyzer_results=results)
        return anonymized.text
    except Exception as e:
        logger.error(f"Output PII Sanitization warning: {e}")
        return text

def get_sql_connection():
    """Establishes secure SQL connection using Databricks environment variables."""
    host = os.getenv("DATABRICKS_HOST")
    http_path = os.getenv("DATABRICKS_HTTP_PATH")
    token = os.getenv("DATABRICKS_TOKEN")

    if not all([host, http_path, token]):
        raise RuntimeError("Missing required environment variables: DATABRICKS_HOST, DATABRICKS_HTTP_PATH, DATABRICKS_TOKEN")

    return databricks.sql.connect(
        server_hostname=host,
        http_path=http_path,
        access_token=token
    )

# Input Models for Tools

class DailySalesInput(BaseModel):
    catalog: str = Field(default="bakehouse_prod", description="Target catalog (bakehouse_dev or bakehouse_prod)")
    start_date: Optional[str] = Field(default=None, description="Start date (YYYY-MM-DD)")
    end_date: Optional[str] = Field(default=None, description="End date (YYYY-MM-DD)")

class ProductSalesInput(BaseModel):
    catalog: str = Field(default="bakehouse_prod", description="Target catalog")
    limit: int = Field(default=10, description="Number of top products to return")

class TopCustomersInput(BaseModel):
    catalog: str = Field(default="bakehouse_prod", description="Target catalog")
    limit: int = Field(default=5, description="Number of top customers to return")

class SentimentInput(BaseModel):
    catalog: str = Field(default="bakehouse_prod", description="Target catalog")

# MCP Tools

@mcp.tool()
def get_daily_sales(params: DailySalesInput) -> str:
    """Retrieves aggregated daily sales performance from the Gold layer."""
    sanitize_input(f"{params.start_date} {params.end_date}")

    where_clause = ""
    query_params = []
    if params.start_date and params.end_date:
        where_clause = "WHERE sale_date >= ? AND sale_date <= ?"
        query_params = [params.start_date, params.end_date]

    query = f"""
        SELECT
            sale_date,
            sum(revenue) as total_revenue,
            sum(orders) as total_orders
        FROM {params.catalog}.gold.daily_sales_by_franchise
        {where_clause}
        GROUP BY sale_date
        ORDER BY sale_date DESC
        LIMIT 30
    """

    with get_sql_connection() as conn:
        with conn.cursor() as cursor:
            cursor.execute(query, query_params)
            rows = cursor.fetchall()

    result_text = f"Daily Sales Summary ({len(rows)} records):\n" + "\n".join([str(dict(r)) for r in rows])
    return sanitize_output(result_text)

@mcp.tool()
def get_sales_by_product(params: ProductSalesInput) -> str:
    """Retrieves top performing products by revenue and units sold from Gold layer."""
    query = f"""
        SELECT
            product,
            revenue,
            units_sold,
            orders
        FROM {params.catalog}.gold.sales_by_product
        ORDER BY revenue DESC
        LIMIT ?
    """

    with get_sql_connection() as conn:
        with conn.cursor() as cursor:
            cursor.execute(query, [params.limit])
            rows = cursor.fetchall()

    result_text = f"Top {params.limit} Products:\n" + "\n".join([str(dict(r)) for r in rows])
    return sanitize_output(result_text)

@mcp.tool()
def get_top_customers(params: TopCustomersInput) -> str:
    """Retrieves top customers by revenue from Gold layer (PII masked by UC & Presidio)."""
    query = f"""
        SELECT
            customer_id,
            revenue,
            orders
        FROM {params.catalog}.gold.top_customers
        ORDER BY revenue DESC
        LIMIT ?
    """

    with get_sql_connection() as conn:
        with conn.cursor() as cursor:
            cursor.execute(query, [params.limit])
            rows = cursor.fetchall()

    result_text = f"Top {params.limit} Customers:\n" + "\n".join([str(dict(r)) for r in rows])
    return sanitize_output(result_text)

@mcp.tool()
def get_sentiment_by_franchise(params: SentimentInput) -> str:
    """Retrieves customer sentiment distribution per franchise from Gold layer."""
    query = f"""
        SELECT
            franchise_id,
            city,
            country,
            sentiment,
            review_count
        FROM {params.catalog}.gold.sentiment_by_franchise
        ORDER BY review_count DESC
        LIMIT 50
    """

    with get_sql_connection() as conn:
        with conn.cursor() as cursor:
            cursor.execute(query)
            rows = cursor.fetchall()

    result_text = f"Franchise Sentiment Breakdown:\n" + "\n".join([str(dict(r)) for r in rows])
    return sanitize_output(result_text)

if __name__ == "__main__":
    mcp.run(transport="sse", host="0.0.0.0", port=8000)
