FROM python:3.11-slim

RUN pip install --no-cache-dir dbt-clickhouse==1.7.7

WORKDIR /usr/app

ENTRYPOINT ["tail", "-f", "/dev/null"]
