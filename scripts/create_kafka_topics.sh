#!/bin/bash
# =============================================================================
# Kafka Topic Creation Script
# Creates the main orders topic and dead-letter queue
# =============================================================================

BOOTSTRAP_SERVER="${KAFKA_BROKER:-kafka:29092}"

echo "📨 Creating Kafka topics..."

kafka-topics --create --if-not-exists \
    --bootstrap-server "$BOOTSTRAP_SERVER" \
    --partitions 3 \
    --replication-factor 1 \
    --topic olist.orders

kafka-topics --create --if-not-exists \
    --bootstrap-server "$BOOTSTRAP_SERVER" \
    --partitions 1 \
    --replication-factor 1 \
    --topic olist.orders.dlq

echo ""
echo "📋 Available topics:"
kafka-topics --list --bootstrap-server "$BOOTSTRAP_SERVER"
echo ""
echo "✅ Topic creation complete."
