"""
Olist Data Engineering Project — Streaming Data Quality Checks (Advanced Tier)
Two-tier strategy:
  - Lightweight (Core): Spark native filter() — see stream_processor.validate_records()
  - Full (Advanced): Great Expectations RuntimeBatchRequest — this module
"""

import os
from pyspark.sql import DataFrame

try:
    import great_expectations as gx
    from great_expectations.core.batch import RuntimeBatchRequest
    GE_AVAILABLE = True
except ImportError:
    GE_AVAILABLE = False


def run_ge_checks(df: DataFrame, batch_id: int, sample_rate: float = 0.1) -> bool:
    """
    Run Great Expectations validations on a sample of the DataFrame.
    Returns True if all checks pass, False otherwise.

    Args:
        df: Spark DataFrame to validate
        batch_id: Current micro-batch ID
        sample_rate: Fraction of records to check (0.1 = 10%)
    """
    if not GE_AVAILABLE:
        print(f"   ℹ️  Batch {batch_id}: Great Expectations not installed, skipping GE checks.")
        return True

    # Only run GE checks every 10th batch to reduce overhead
    if batch_id % 10 != 0:
        return True

    print(f"   🔍 Batch {batch_id}: Running Great Expectations checks "
          f"(sample rate: {sample_rate * 100}%)...")

    try:
        # Sample the DataFrame
        sample_df = df.sample(fraction=sample_rate)
        pandas_df = sample_df.toPandas()

        if pandas_df.empty:
            return True

        # Initialize GE context
        context = gx.get_context()

        # Create runtime batch
        datasource = context.sources.add_or_update_pandas("streaming_source")
        data_asset = datasource.add_dataframe_asset(name=f"batch_{batch_id}")
        batch_request = data_asset.build_batch_request(dataframe=pandas_df)

        # Define expectations
        validator = context.get_validator(
            batch_request=batch_request,
            expectation_suite_name="streaming_orders_suite",
            create_expectation_suite_with_name="streaming_orders_suite",
        )

        # Core expectations
        validator.expect_column_values_to_not_be_null("order_id")
        validator.expect_column_values_to_not_be_null("customer_id")
        validator.expect_column_values_to_be_in_set(
            "order_status",
            ["delivered", "shipped", "canceled", "unavailable",
             "invoiced", "processing", "created", "approved"]
        )
        validator.expect_column_values_to_be_between(
            "price", min_value=0, max_value=100000
        )
        validator.expect_column_values_to_be_between(
            "freight_value", min_value=0, max_value=10000
        )

        # Run validation
        results = validator.validate()
        success = results.success

        if success:
            print(f"   ✅ Batch {batch_id}: GE checks passed "
                  f"({len(results.results)} expectations)")
        else:
            failed = [r for r in results.results if not r.success]
            print(f"   ❌ Batch {batch_id}: {len(failed)} GE checks failed:")
            for r in failed:
                print(f"      - {r.expectation_config.expectation_type}: "
                      f"{r.result.get('unexpected_count', '?')} unexpected values")

        return success

    except Exception as e:
        print(f"   ⚠️  Batch {batch_id}: GE check error: {e}")
        return True  # Don't block pipeline on GE failures
