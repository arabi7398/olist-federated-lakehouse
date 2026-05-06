FROM apache/spark:3.4.1

USER root

# Install curl (not included in apache/spark-py base)
RUN apt-get update && apt-get install -y --no-install-recommends curl && \
    rm -rf /var/lib/apt/lists/*

# Install Python dependencies (GE omitted — requires Python 3.9+; handled as optional import)
RUN pip3 install --upgrade pip && \
    pip3 install --default-timeout=1000 --retries=10 --no-cache-dir \
    kafka-python==2.0.2 \
    psycopg2-binary==2.9.9 \
    boto3==1.34.0

# Download required JARs for connectors into /opt/spark/jars/
RUN curl -skL --retry 5 --retry-delay 5 https://repo1.maven.org/maven2/org/apache/spark/spark-sql-kafka-0-10_2.12/3.4.1/spark-sql-kafka-0-10_2.12-3.4.1.jar -o /opt/spark/jars/spark-sql-kafka.jar
RUN curl -skL --retry 5 --retry-delay 5 https://repo1.maven.org/maven2/org/apache/kafka/kafka-clients/3.4.1/kafka-clients-3.4.1.jar -o /opt/spark/jars/kafka-clients.jar
RUN curl -skL --retry 5 --retry-delay 5 https://repo1.maven.org/maven2/org/apache/spark/spark-token-provider-kafka-0-10_2.12/3.4.1/spark-token-provider-kafka-0-10_2.12-3.4.1.jar -o /opt/spark/jars/spark-token-provider-kafka.jar
RUN curl -skL --retry 5 --retry-delay 5 https://repo1.maven.org/maven2/org/apache/commons/commons-pool2/2.11.1/commons-pool2-2.11.1.jar -o /opt/spark/jars/commons-pool2.jar
RUN curl -skL --retry 5 --retry-delay 5 https://jdbc.postgresql.org/download/postgresql-42.7.1.jar -o /opt/spark/jars/postgresql-jdbc.jar
RUN curl -skL --retry 5 --retry-delay 5 https://repo1.maven.org/maven2/com/microsoft/sqlserver/mssql-jdbc/12.4.2.jre11/mssql-jdbc-12.4.2.jre11.jar -o /opt/spark/jars/mssql-jdbc.jar
RUN curl -skL --retry 5 --retry-delay 5 https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-aws/3.3.4/hadoop-aws-3.3.4.jar -o /opt/spark/jars/hadoop-aws.jar
RUN curl -skL --retry 5 --retry-delay 5 https://repo1.maven.org/maven2/com/amazonaws/aws-java-sdk-bundle/1.12.262/aws-java-sdk-bundle-1.12.262.jar -o /opt/spark/jars/aws-java-sdk-bundle.jar
RUN curl -skL --retry 5 --retry-delay 5 https://repo1.maven.org/maven2/io/github/spark-redshift-community/spark-redshift_2.12/6.2.0-spark_3.4/spark-redshift_2.12-6.2.0-spark_3.4.jar -o /opt/spark/jars/spark-redshift.jar
RUN curl -skL --retry 5 --retry-delay 5 https://s3.amazonaws.com/redshift-downloads/drivers/jdbc/2.1.0.9/redshift-jdbc42-2.1.0.9.jar -o /opt/spark/jars/redshift-jdbc.jar
RUN chmod 644 /opt/spark/jars/*.jar && chown 185:0 /opt/spark/jars/*.jar

# Remove custom classpath override as jars are in standard path
# ENV SPARK_CLASSPATH="/opt/spark/jars/*"

# Create checkpoint directory
RUN mkdir -p /checkpoints && chmod 777 /checkpoints

WORKDIR /app

USER 185
