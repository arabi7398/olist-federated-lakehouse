import os
import pandas as pd
from datetime import datetime, timedelta
import random
import uuid

DATA_DIR = os.path.join(os.path.dirname(__file__), '..', 'data')
os.makedirs(DATA_DIR, exist_ok=True)

# Generate 50 items for each type
num_records = 50

# 1. Customers
customers = []
for i in range(num_records):
    customers.append({
        'customer_id': f'cust_{i}',
        'customer_unique_id': f'unique_{i}',
        'customer_zip_code_prefix': '12345',
        'customer_city': 'Sao Paulo',
        'customer_state': 'SP'
    })
pd.DataFrame(customers).to_csv(os.path.join(DATA_DIR, 'olist_customers_dataset.csv'), index=False)

# 2. Sellers
sellers = []
for i in range(num_records):
    sellers.append({
        'seller_id': f'seller_{i}',
        'seller_zip_code_prefix': '54321',
        'seller_city': 'Rio de Janeiro',
        'seller_state': 'RJ'
    })
pd.DataFrame(sellers).to_csv(os.path.join(DATA_DIR, 'olist_sellers_dataset.csv'), index=False)

# 3. Products
products = []
for i in range(num_records):
    products.append({
        'product_id': f'prod_{i}',
        'product_category_name': 'electronics',
        'product_weight_g': random.randint(100, 5000),
        'product_length_cm': random.randint(10, 100),
        'product_height_cm': random.randint(10, 100),
        'product_width_cm': random.randint(10, 100)
    })
pd.DataFrame(products).to_csv(os.path.join(DATA_DIR, 'olist_products_dataset.csv'), index=False)

# 4. Reviews
reviews = []
for i in range(num_records):
    reviews.append({
        'review_id': str(uuid.uuid4()),
        'order_id': f'order_{i}',
        'review_score': random.randint(1, 5),
        'review_comment_title': 'Good',
        'review_comment_message': 'Great product!',
        'review_creation_date': '2023-01-01 00:00:00',
        'review_answer_timestamp': '2023-01-02 00:00:00'
    })
pd.DataFrame(reviews).to_csv(os.path.join(DATA_DIR, 'olist_order_reviews_dataset.csv'), index=False)

# 5. Orders
orders = []
start_date = datetime(2023, 1, 1)
for i in range(num_records):
    purchase_time = start_date + timedelta(days=i)
    orders.append({
        'order_id': f'order_{i}',
        'customer_id': f'cust_{i}',
        'order_status': 'delivered',
        'order_purchase_timestamp': purchase_time.strftime('%Y-%m-%d %H:%M:%S'),
        'order_approved_at': (purchase_time + timedelta(hours=1)).strftime('%Y-%m-%d %H:%M:%S'),
        'order_delivered_carrier_date': (purchase_time + timedelta(days=1)).strftime('%Y-%m-%d %H:%M:%S'),
        'order_delivered_customer_date': (purchase_time + timedelta(days=3)).strftime('%Y-%m-%d %H:%M:%S'),
        'order_estimated_delivery_date': (purchase_time + timedelta(days=10)).strftime('%Y-%m-%d %H:%M:%S')
    })
pd.DataFrame(orders).to_csv(os.path.join(DATA_DIR, 'olist_orders_dataset.csv'), index=False)

# 6. Order Items
order_items = []
for i in range(num_records):
    # 1 to 3 items per order
    for j in range(random.randint(1, 3)):
        order_items.append({
            'order_id': f'order_{i}',
            'order_item_id': j + 1,
            'product_id': f'prod_{random.randint(0, num_records-1)}',
            'seller_id': f'seller_{random.randint(0, num_records-1)}',
            'shipping_limit_date': (start_date + timedelta(days=i+5)).strftime('%Y-%m-%d %H:%M:%S'),
            'price': round(random.uniform(10.0, 500.0), 2),
            'freight_value': round(random.uniform(5.0, 50.0), 2)
        })
pd.DataFrame(order_items).to_csv(os.path.join(DATA_DIR, 'olist_order_items_dataset.csv'), index=False)

print("✅ Dummy data successfully generated in data/ folder!")
