"""
Olist Data Engineering Project — Kafka Producer
Reads orders + order items CSVs, joins them into nested JSON messages,
and publishes to Kafka with configurable rate, loop mode, and bad-record injection.

Usage:
    python producer.py [--rate 10] [--loop] [--inject-bad-records 5]
"""

import argparse
import json
import os
import random
import sys
import time
from datetime import datetime, timedelta

import pandas as pd
from kafka import KafkaProducer
from kafka.errors import NoBrokersAvailable


# ── Configuration ────────────────────────────────────────────────────────────

KAFKA_BROKER = os.getenv("KAFKA_BROKER", "localhost:9092")
KAFKA_TOPIC = os.getenv("KAFKA_TOPIC", "olist.orders")
DATA_DIR = os.getenv("DATA_DIR", "/data")


# ── Helpers ──────────────────────────────────────────────────────────────────

def create_producer(broker: str, retries: int = 5, delay: float = 3.0) -> KafkaProducer:
    """Create Kafka producer with retry logic for startup ordering."""
    for attempt in range(1, retries + 1):
        try:
            producer = KafkaProducer(
                bootstrap_servers=broker,
                value_serializer=lambda v: json.dumps(v, default=str).encode("utf-8"),
                key_serializer=lambda k: k.encode("utf-8") if k else None,
                max_request_size=1048576,  # 1 MB
                acks="all",
                retries=3,
            )
            print(f"✅ Connected to Kafka broker: {broker}")
            return producer
        except NoBrokersAvailable:
            print(f"⏳ Attempt {attempt}/{retries} — Kafka not ready, "
                  f"retrying in {delay}s...")
            time.sleep(delay)
    print("❌ Could not connect to Kafka. Exiting.")
    sys.exit(1)


def load_and_join_data(data_dir: str) -> pd.DataFrame:
    """Load orders and order items CSVs, join into nested structure."""
    orders_path = os.path.join(data_dir, "olist_orders_dataset.csv")
    items_path = os.path.join(data_dir, "olist_order_items_dataset.csv")

    print(f"📥 Loading orders from: {orders_path}")
    orders_df = pd.read_csv(orders_path)

    if os.path.exists(items_path):
        print(f"📥 Loading order items from: {items_path}")
        items_df = pd.read_csv(items_path)
    else:
        print(f"⚠️  {items_path} not found — proceeding without items.")
        items_df = pd.DataFrame()

    print(f"   Orders: {len(orders_df)} rows")
    if not items_df.empty:
        print(f"   Items:  {len(items_df)} rows")

    return orders_df, items_df


def build_order_message(order_row: pd.Series, items_df: pd.DataFrame) -> dict:
    """Construct a nested JSON message for a single order."""
    order_id = order_row["order_id"]

    message = {
        "order_id": order_id,
        "customer_id": order_row.get("customer_id"),
        "order_status": order_row.get("order_status"),
        "order_purchase_timestamp": order_row.get("order_purchase_timestamp"),
        "order_approved_at": order_row.get("order_approved_at"),
        "order_delivered_carrier_date": order_row.get("order_delivered_carrier_date"),
        "order_delivered_customer_date": order_row.get("order_delivered_customer_date"),
        "order_estimated_delivery_date": order_row.get("order_estimated_delivery_date"),
    }

    # Add nested items array
    if not items_df.empty:
        order_items = items_df[items_df["order_id"] == order_id]
        message["items"] = [
            {
                "order_item_id": int(item.get("order_item_id", 0)),
                "product_id": item.get("product_id"),
                "seller_id": item.get("seller_id"),
                "shipping_limit_date": item.get("shipping_limit_date"),
                "price": float(item.get("price", 0)),
                "freight_value": float(item.get("freight_value", 0)),
            }
            for _, item in order_items.iterrows()
        ]
    else:
        message["items"] = []

    return message


def build_bad_record() -> dict:
    """Generate a malformed record for DLQ testing."""
    return {
        "order_id": None,  # null key — will fail QC
        "customer_id": "",
        "order_status": "INVALID_STATUS",
        "order_purchase_timestamp": "not-a-date",
        "price": -999.99,  # negative price
        "items": [],
        "_injected_bad_record": True,
    }


def shift_timestamps(message: dict, offset: timedelta) -> dict:
    """Shift all timestamp fields forward by offset to keep data fresh."""
    ts_fields = [
        "order_purchase_timestamp",
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "order_estimated_delivery_date",
    ]
    for field in ts_fields:
        val = message.get(field)
        if val and isinstance(val, str) and val != "not-a-date":
            try:
                dt = datetime.strptime(val, "%Y-%m-%d %H:%M:%S")
                message[field] = (dt + offset).strftime("%Y-%m-%d %H:%M:%S")
            except ValueError:
                pass  # skip unparseable
    return message


# ── Main ─────────────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(description="Olist Kafka Producer")
    parser.add_argument("--rate", type=int, default=int(os.getenv("PRODUCER_RATE", "10")),
                        help="Messages per second (default: 10)")
    parser.add_argument("--loop", action="store_true",
                        default=os.getenv("PRODUCER_LOOP", "false").lower() == "true",
                        help="Loop infinitely with timestamp shifting")
    parser.add_argument("--inject-bad-records", type=int, default=0,
                        help="Number of bad records to inject per loop")
    args = parser.parse_args()

    producer = create_producer(KAFKA_BROKER)
    orders_df, items_df = load_and_join_data(DATA_DIR)

    # Calculate dataset time span for timestamp shifting
    if "order_purchase_timestamp" in orders_df.columns:
        try:
            timestamps = pd.to_datetime(orders_df["order_purchase_timestamp"], errors="coerce")
            # Convert to Python timedelta to avoid pandas nanosecond overflow
            time_span = timedelta(days=(timestamps.max() - timestamps.min()).days)
        except Exception:
            time_span = timedelta(days=365)
    else:
        time_span = timedelta(days=365)

    loop_count = 0
    total_sent = 0
    delay = 1.0 / args.rate if args.rate > 0 else 0

    print(f"\n🚀 Starting producer — rate: {args.rate} msg/s, "
          f"loop: {args.loop}, bad records/loop: {args.inject_bad_records}")
    print(f"   Topic: {KAFKA_TOPIC}")
    print(f"   Broker: {KAFKA_BROKER}\n")

    try:
        while True:
            loop_count += 1
            # Cap offset to prevent dates beyond dim_date range (2030)
            max_offset_days = 365 * 7  # ~7 years forward from base data
            raw_offset_days = time_span.days * loop_count
            capped_days = min(raw_offset_days, max_offset_days)
            offset = timedelta(days=capped_days, seconds=random.randint(0, 3600))

            # Shuffle order to simulate realistic stream
            shuffled = orders_df.sample(frac=1).reset_index(drop=True)

            for idx, (_, order_row) in enumerate(shuffled.iterrows()):
                message = build_order_message(order_row, items_df)

                # Shift timestamps on subsequent loops
                if loop_count > 1:
                    message = shift_timestamps(message, offset)

                producer.send(
                    KAFKA_TOPIC,
                    key=message.get("order_id"),
                    value=message,
                )
                total_sent += 1

                if total_sent % 500 == 0:
                    print(f"   📤 Sent {total_sent} messages "
                          f"(loop {loop_count}, batch {idx + 1}/{len(shuffled)})")

                time.sleep(delay)

            # Inject bad records at end of each loop
            for i in range(args.inject_bad_records):
                bad = build_bad_record()
                producer.send(KAFKA_TOPIC, key=None, value=bad)
                total_sent += 1
                print(f"   💀 Injected bad record #{i + 1}")

            producer.flush()
            print(f"\n✅ Loop {loop_count} complete — {total_sent} total messages sent.")

            if not args.loop:
                break

            print(f"🔄 Starting loop {loop_count + 1} "
                  f"(timestamps shifted by +{offset.days} days)...\n")

    except KeyboardInterrupt:
        print(f"\n⛔ Producer stopped. Total messages sent: {total_sent}")
    finally:
        producer.close()


if __name__ == "__main__":
    main()
