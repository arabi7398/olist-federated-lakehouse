"""
Tests for the data quality checks module.
"""

import sys
import os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "streaming"))

from quality_checks import run_ge_checks, GE_AVAILABLE


class TestQualityChecks:
    """Test Great Expectations integration (or graceful skip)."""

    def test_ge_available_flag(self):
        """GE should be importable or flag should be False."""
        assert isinstance(GE_AVAILABLE, bool)

    def test_ge_checks_on_valid_data(self, sample_orders):
        """GE checks should pass on valid sample data."""
        result = run_ge_checks(sample_orders, batch_id=10, sample_rate=1.0)
        # Should return True (pass or skip if GE not installed)
        assert result is True

    def test_ge_checks_skip_non_10th_batch(self, sample_orders):
        """GE checks only run every 10th batch."""
        result = run_ge_checks(sample_orders, batch_id=3, sample_rate=1.0)
        assert result is True  # Skipped, returns True
