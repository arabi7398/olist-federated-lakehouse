"""
Olist Data Engineering Project — MongoDB Initialization
Loads products and reviews CSVs into MongoDB collections with indexes.
Runs as an init container after MongoDB health check passes.
"""

import os
import pandas as pd
from pymongo import MongoClient, ASCENDING


def get_mongo_client() -> MongoClient:
    """Create MongoDB client from environment variables."""
    host = os.getenv("MONGO_HOST", "localhost")
    port = int(os.getenv("MONGO_PORT", "27017"))
    user = os.getenv("MONGO_USER", "root")
    password = os.getenv("MONGO_PASSWORD", "mongopw")
    return MongoClient(
        host=host,
        port=port,
        username=user,
        password=password,
        authSource="admin",
    )


def load_csv_to_collection(
    db, collection_name: str, csv_path: str, index_field: str
) -> None:
    """Load a CSV file into a MongoDB collection (idempotent)."""
    collection = db[collection_name]

    if collection.count_documents({}) > 0:
        print(f"  ℹ️  Collection '{collection_name}' already populated "
              f"({collection.count_documents({})} docs), skipping.")
        return

    print(f"  📥 Loading '{csv_path}' into '{collection_name}'...")
    df = pd.read_csv(csv_path)
    records = df.to_dict(orient="records")
    collection.insert_many(records)

    # Create index
    collection.create_index([(index_field, ASCENDING)], unique=True)
    print(f"  ✅ Loaded {len(records)} documents, "
          f"index on '{index_field}' created.")


def main():
    print("🍃 MongoDB Initialization Starting...")

    client = get_mongo_client()
    db = client["olist"]

    data_dir = "/data"

    # Load products
    products_csv = os.path.join(data_dir, "olist_products_dataset.csv")
    if os.path.exists(products_csv):
        load_csv_to_collection(db, "products", products_csv, "product_id")
    else:
        print(f"  ⚠️  {products_csv} not found, skipping products.")

    # Load reviews
    reviews_csv = os.path.join(data_dir, "olist_order_reviews_dataset.csv")
    if os.path.exists(reviews_csv):
        load_csv_to_collection(db, "reviews", reviews_csv, "review_id")
    else:
        print(f"  ⚠️  {reviews_csv} not found, skipping reviews.")

    # Verification
    print("\n📊 Collection Summary:")
    for coll_name in ["products", "reviews"]:
        count = db[coll_name].count_documents({})
        print(f"  {coll_name}: {count} documents")

    client.close()
    print("\n🍃 MongoDB Initialization Complete.")


if __name__ == "__main__":
    main()
