import great_expectations as gx
import os
import sys

def main():
    gx_dir = os.path.join(os.path.dirname(os.path.dirname(__file__)), 'great_expectations')
    os.makedirs(gx_dir, exist_ok=True)
    
    print("Initializing GX Context...")
    context = gx.get_context(mode="file", project_root_dir=gx_dir)

    ds_name = "olist_postgres"
    print(f"Configuring Datasource '{ds_name}'...")
    try:
        datasource = context.data_sources.get(ds_name)
        print("Datasource already exists.")
    except Exception:
        datasource = context.data_sources.add_postgres(
            name=ds_name,
            connection_string="postgresql+psycopg2://olist_user:olist_pass@localhost:5433/olist"
        )
    
    # Orders Asset
    try:
        asset_orders = datasource.get_asset("fact_orders")
    except Exception:
        asset_orders = datasource.add_table_asset(name="fact_orders", table_name="fact_orders", schema_name="public")

    try:
        bd_orders = asset_orders.get_batch_definition("whole_table")
    except Exception:
        bd_orders = asset_orders.add_batch_definition_whole_table("whole_table")

    # Customers Asset
    try:
        asset_customers = datasource.get_asset("stg_customers")
    except Exception:
        asset_customers = datasource.add_table_asset(name="stg_customers", table_name="stg_customers", schema_name="public_staging")

    try:
        bd_customers = asset_customers.get_batch_definition("whole_table")
    except Exception:
        bd_customers = asset_customers.add_batch_definition_whole_table("whole_table")

    print("Building Expectation Suites...")
    # Orders Suite
    suite_orders_name = "orders.quality"
    try:
        suite_orders = context.suites.get(suite_orders_name)
    except Exception:
        suite_orders = gx.ExpectationSuite(name=suite_orders_name)
        suite_orders.add_expectation(gx.expectations.ExpectColumnValuesToNotBeNull(column="order_id"))
        suite_orders.add_expectation(gx.expectations.ExpectColumnValuesToBeInSet(column="order_status", value_set=["delivered", "shipped", "canceled", "invoiced", "processing", "approved", "unavailable"]))
        suite_orders.add_expectation(gx.expectations.ExpectColumnValuesToBeBetween(column="price", min_value=0))
        context.suites.add(suite_orders)

    # Customers Suite
    suite_customers_name = "customers.quality"
    try:
        suite_customers = context.suites.get(suite_customers_name)
    except Exception:
        suite_customers = gx.ExpectationSuite(name=suite_customers_name)
        suite_customers.add_expectation(gx.expectations.ExpectColumnValuesToNotBeNull(column="customer_id"))
        suite_customers.add_expectation(gx.expectations.ExpectColumnValuesToMatchRegex(column="customer_state", regex="^[A-Z]{2}$"))
        context.suites.add(suite_customers)

    print("Building Validation Definitions...")
    try:
        vd_orders = context.validation_definitions.get("validate_orders")
    except Exception:
        vd_orders = gx.ValidationDefinition(name="validate_orders", data=bd_orders, suite=suite_orders)
        context.validation_definitions.add(vd_orders)

    try:
        vd_customers = context.validation_definitions.get("validate_customers")
    except Exception:
        vd_customers = gx.ValidationDefinition(name="validate_customers", data=bd_customers, suite=suite_customers)
        context.validation_definitions.add(vd_customers)

    print("Building and Running Checkpoint...")
    checkpoint_name = "daily_olist_checkpoint"
    try:
        checkpoint = context.checkpoints.get(checkpoint_name)
    except Exception:
        checkpoint = gx.Checkpoint(
            name=checkpoint_name,
            validation_definitions=[vd_orders, vd_customers],
            actions=[gx.checkpoint.actions.UpdateDataDocsAction(name="update_data_docs")]
        )
        context.checkpoints.add(checkpoint)

    results = checkpoint.run()
    
    print("\n" + "="*40)
    print("--- VALIDATION RESULTS ---")
    print(f"Success: {results.success}")
    print("="*40)
    
    print("Building Data Docs...")
    context.build_data_docs()
    
    if not results.success:
        sys.exit(1)

if __name__ == "__main__":
    main()
