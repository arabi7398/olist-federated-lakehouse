.PHONY: up up-full up-monitoring down logs test produce dbt-run dbt-test destroy-aws clean

# ── Core Stack ───────────────────────────────────────────────────────────────
up:
	docker compose up -d
	@echo "✅ Core services started. UIs:"
	@echo "   Spark UI:        http://localhost:4040"
	@echo "   MinIO Console:   http://localhost:9001"
	@echo "   Mongo Express:   http://localhost:8082"
	@echo "   Schema Registry: http://localhost:8081"

down:
	docker compose --profile monitoring --profile orchestration --profile lineage down

clean:
	docker compose --profile monitoring --profile orchestration --profile lineage down -v
	@echo "🗑️  All containers and volumes removed."

# ── Full Stack ───────────────────────────────────────────────────────────────
up-full:
	docker compose --profile monitoring --profile orchestration up -d
	@echo "✅ Full stack started. Additional UIs:"
	@echo "   Grafana:    http://localhost:3000  (admin/admin)"
	@echo "   Prometheus: http://localhost:9090"
	@echo "   Airflow:    http://localhost:8080"

up-monitoring:
	docker compose --profile monitoring up -d

up-orchestration:
	docker compose --profile orchestration up -d

up-lineage:
	docker compose --profile lineage up -d

# ── Logs ─────────────────────────────────────────────────────────────────────
logs:
	docker compose logs -f

logs-spark:
	docker compose logs -f spark

logs-kafka:
	docker compose logs -f kafka

logs-producer:
	docker compose logs -f producer

# ── Producer ─────────────────────────────────────────────────────────────────
produce:
	docker compose run --rm producer python /app/producer.py

produce-loop:
	docker compose run --rm producer python /app/producer.py --loop

produce-bad:
	docker compose run --rm producer python /app/producer.py --inject-bad-records 5

# ── Testing ──────────────────────────────────────────────────────────────────
test:
	pytest tests/ -v

# ── dbt ──────────────────────────────────────────────────────────────────────
dbt-run:
	cd warehouse/dbt_project && dbt run --target $${DBT_TARGET:-local}

dbt-test:
	cd warehouse/dbt_project && dbt test --target $${DBT_TARGET:-local}

dbt-docs:
	cd warehouse/dbt_project && dbt docs generate && dbt docs serve

# ── AWS Teardown (Stretch) ───────────────────────────────────────────────────
destroy-aws:
	@echo "⚠️  This will destroy all AWS resources!"
	cd terraform && bash destroy.sh

# ── Status ───────────────────────────────────────────────────────────────────
status:
	docker compose ps
	@echo ""
	@echo "📊 Kafka Topics:"
	@docker compose exec kafka kafka-topics --list --bootstrap-server localhost:9092 2>/dev/null || echo "   Kafka not running"
