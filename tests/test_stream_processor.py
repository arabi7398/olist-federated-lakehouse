"""
Tests for the PySpark stream processor — parsing, validation, joins.
Uses local SparkSession fixtures (no Kafka dependency).
"""

import sys
import os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "streaming"))

from stream_processor import validate_records


class TestValidateRecords:
    """Test lightweight data quality validation."""

    def test_valid_records_pass(self, sample_orders):
        valid_df, invalid_df = validate_records(sample_orders)
        assert valid_df.count() == 2
        assert invalid_df.count() == 0

    def test_bad_records_flagged(self, bad_records):
        valid_df, invalid_df = validate_records(bad_records)
        assert valid_df.count() == 0
        assert invalid_df.count() == 2

    def test_invalid_records_have_failure_reason(self, bad_records):
        _, invalid_df = validate_records(bad_records)
        reasons = [row.failure_reason for row in invalid_df.collect()]
        assert all(r is not None for r in reasons)

    def test_mixed_batch(self, spark, sample_orders, bad_records):
        mixed = sample_orders.union(bad_records)
        valid_df, invalid_df = validate_records(mixed)
        assert valid_df.count() == 2
        assert invalid_df.count() == 2
