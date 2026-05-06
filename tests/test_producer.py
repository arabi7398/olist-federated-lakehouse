"""
Tests for the Kafka producer — message construction, serialization, loop logic.
"""

import json
import pandas as pd
import pytest

# Add parent dir to path for imports
import sys
import os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "producer"))

from producer import build_order_message, build_bad_record, shift_timestamps
from datetime import timedelta


class TestBuildOrderMessage:
    """Test nested JSON message construction."""

    def test_basic_order_with_items(self):
        order = pd.Series({
            "order_id": "abc123",
            "customer_id": "cust_001",
            "order_status": "delivered",
            "order_purchase_timestamp": "2023-01-15 10:30:00",
            "order_approved_at": "2023-01-15 11:00:00",
            "order_delivered_carrier_date": None,
            "order_delivered_customer_date": None,
            "order_estimated_delivery_date": "2023-01-25 00:00:00",
        })
        items_df = pd.DataFrame([{
            "order_id": "abc123",
            "order_item_id": 1,
            "product_id": "prod_001",
            "seller_id": "seller_001",
            "shipping_limit_date": "2023-01-20",
            "price": 99.90,
            "freight_value": 15.50,
        }])

        msg = build_order_message(order, items_df)

        assert msg["order_id"] == "abc123"
        assert msg["customer_id"] == "cust_001"
        assert len(msg["items"]) == 1
        assert msg["items"][0]["price"] == 99.90

    def test_order_without_items(self):
        order = pd.Series({
            "order_id": "xyz789",
            "customer_id": "cust_002",
            "order_status": "shipped",
            "order_purchase_timestamp": "2023-02-01 08:00:00",
            "order_approved_at": None,
            "order_delivered_carrier_date": None,
            "order_delivered_customer_date": None,
            "order_estimated_delivery_date": None,
        })
        msg = build_order_message(order, pd.DataFrame())

        assert msg["order_id"] == "xyz789"
        assert msg["items"] == []

    def test_message_is_json_serializable(self):
        order = pd.Series({
            "order_id": "test_ser",
            "customer_id": "c1",
            "order_status": "created",
            "order_purchase_timestamp": "2023-01-01 00:00:00",
            "order_approved_at": None,
            "order_delivered_carrier_date": None,
            "order_delivered_customer_date": None,
            "order_estimated_delivery_date": None,
        })
        msg = build_order_message(order, pd.DataFrame())
        serialized = json.dumps(msg, default=str)
        assert isinstance(serialized, str)


class TestBadRecord:
    """Test malformed record generation."""

    def test_bad_record_has_null_order_id(self):
        bad = build_bad_record()
        assert bad["order_id"] is None

    def test_bad_record_has_negative_price(self):
        bad = build_bad_record()
        assert bad["price"] < 0

    def test_bad_record_is_flagged(self):
        bad = build_bad_record()
        assert bad["_injected_bad_record"] is True


class TestTimestampShifting:
    """Test timestamp forward-shifting for loop mode."""

    def test_shift_forward(self):
        msg = {
            "order_id": "test",
            "order_purchase_timestamp": "2023-01-15 10:30:00",
            "order_approved_at": "2023-01-15 11:00:00",
            "order_delivered_carrier_date": None,
        }
        shifted = shift_timestamps(msg, timedelta(days=365))

        assert shifted["order_purchase_timestamp"] == "2024-01-15 10:30:00"
        assert shifted["order_approved_at"] == "2024-01-15 11:00:00"
        assert shifted["order_delivered_carrier_date"] is None

    def test_shift_preserves_bad_timestamps(self):
        msg = {
            "order_purchase_timestamp": "not-a-date",
        }
        shifted = shift_timestamps(msg, timedelta(days=10))
        assert shifted["order_purchase_timestamp"] == "not-a-date"
