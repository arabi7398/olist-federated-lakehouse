"""
Olist Test Fixtures — Spark session and MemoryStream for Kafka-free testing.
"""

import pytest
from pyspark.sql import SparkSession
from pyspark.sql.types import (
    StructType, StructField, StringType, DoubleType, IntegerType, ArrayType
)


# Schema matching the Kafka producer output
ITEM_SCHEMA = StructType([
    StructField("order_item_id", IntegerType()),
    StructField("product_id", StringType()),
    StructField("seller_id", StringType()),
    StructField("shipping_limit_date", StringType()),
    StructField("price", DoubleType()),
    StructField("freight_value", DoubleType()),
])

ORDER_SCHEMA = StructType([
    StructField("order_id", StringType()),
    StructField("customer_id", StringType()),
    StructField("order_status", StringType()),
    StructField("order_purchase_timestamp", StringType()),
    StructField("order_approved_at", StringType()),
    StructField("order_delivered_carrier_date", StringType()),
    StructField("order_delivered_customer_date", StringType()),
    StructField("order_estimated_delivery_date", StringType()),
    StructField("items", ArrayType(ITEM_SCHEMA)),
    StructField("_injected_bad_record", StringType()),
])


@pytest.fixture(scope="session")
def spark():
    """Create a local SparkSession for testing."""
    session = (
        SparkSession.builder
        .master("local[2]")
        .appName("OlistTests")
        .config("spark.sql.shuffle.partitions", "2")
        .config("spark.ui.enabled", "false")
        .getOrCreate()
    )
    yield session
    session.stop()


@pytest.fixture
def sample_orders(spark):
    """Create a sample orders DataFrame for testing."""
    data = [
        ("order_001", "cust_001", "delivered", "2023-01-15 10:30:00",
         "2023-01-15 11:00:00", None, None, "2023-01-25 00:00:00",
         [{"order_item_id": 1, "product_id": "prod_001", "seller_id": "seller_001",
           "shipping_limit_date": "2023-01-20 00:00:00", "price": 99.90, "freight_value": 15.50}],
         None),
        ("order_002", "cust_002", "shipped", "2023-01-16 14:00:00",
         "2023-01-16 15:00:00", None, None, "2023-01-26 00:00:00",
         [{"order_item_id": 1, "product_id": "prod_002", "seller_id": "seller_002",
           "shipping_limit_date": "2023-01-21 00:00:00", "price": 49.00, "freight_value": 10.00}],
         None),
    ]
    return spark.createDataFrame(data, ORDER_SCHEMA)


@pytest.fixture
def bad_records(spark):
    """Create bad records for DLQ testing."""
    data = [
        (None, "", "INVALID", "not-a-date", None, None, None, None, [], "true"),
        ("", "cust_003", "delivered", "2023-01-17 09:00:00",
         None, None, None, None, [], None),
    ]
    return spark.createDataFrame(data, ORDER_SCHEMA)
