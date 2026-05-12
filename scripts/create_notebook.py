import json

notebook_content = {
 "cells": [
  {
   "cell_type": "markdown",
   "metadata": {},
   "source": [
    "# Olist Sentiment Analysis - Phase 8 Graduation Feature\n",
    "### AI/ML Layer: Spark + MongoDB + MLflow"
   ]
  },
  {
   "cell_type": "code",
   "execution_count": None,
   "metadata": {},
   "outputs": [],
   "source": [
    "from pyspark.sql import SparkSession\n",
    "from pyspark.sql.functions import col, when\n",
    "import mlflow\n",
    "\n",
    "# 1. Initialize Spark session\n",
    "spark = SparkSession.builder \\\n",
    "    .appName(\"OlistSentimentAnalysis\") \\\n",
    "    .getOrCreate()\n",
    "\n",
    "print(\"Spark Session Active\")"
   ]
  },
  {
   "cell_type": "code",
   "execution_count": None,
   "metadata": {},
   "outputs": [],
   "source": [
    "# 2. Read raw reviews from MongoDB via the Federated Layer (Trino)\n",
    "# In the Jupyter container, we can also use the MongoDB Spark Connector\n",
    "try:\n",
    "    df_reviews = spark.read.format(\"mongodb\") \\\n",
    "        .option(\"database\", \"olist\") \\\n",
    "        .option(\"collection\", \"reviews\") \\\n",
    "        .load()\n",
    "    print(f\"Successfully loaded {df_reviews.count()} reviews from MongoDB\")\n",
    "except Exception as e:\n",
    "    print(f\"Error loading data: {e}\")"
   ]
  },
  {
   "cell_type": "code",
   "execution_count": None,
   "metadata": {},
   "outputs": [],
   "source": [
    "# 3. Sentiment Classification Logic\n",
    "df_sentiment = df_reviews.withColumn(\"sentiment\", \n",
    "    when(col(\"review_score\") >= 4, \"Positive\")\n",
    "    .when(col(\"review_score\") <= 2, \"Negative\")\n",
    "    .otherwise(\"Neutral\"))\n",
    "\n",
    "df_sentiment.select(\"review_comment_message\", \"review_score\", \"sentiment\").show(10)"
   ]
  },
  {
   "cell_type": "code",
   "execution_count": None,
   "metadata": {},
   "outputs": [],
   "source": [
    "# 4. Log Metrics to MLflow\n",
    "mlflow.set_tracking_uri(\"http://mlflow:5000\")\n",
    "with mlflow.start_run(run_name=\"Graduation_Demo_Sentiment\"):\n",
    "    mlflow.log_param(\"model_type\", \"Rule-Based Sentiment\")\n",
    "    avg_score = df_reviews.agg({\"review_score\": \"avg\"}).collect()[0][0]\n",
    "    mlflow.log_metric(\"avg_review_score\", avg_score)\n",
    "    print(f\"MLflow Tracking Complete. Average Score: {avg_score}\")"
   ]
  }
 ],
 "metadata": {
  "kernelspec": {
   "display_name": "Python 3 (ipykernel)",
   "language": "python",
   "name": "python3"
  },
  "language_info": {
   "codemirror_mode": {
    "name": "ipython",
    "version": 3
   },
   "file_extension": ".py",
   "mimetype": "text/x-python",
   "name": "python",
   "nbconvert_exporter": "python",
   "pygments_lexer": "ipython3",
   "version": "3.10.12"
  }
 },
 "nbformat": 4,
 "nbformat_minor": 5
}

with open('ml/notebooks/sentiment_analysis.ipynb', 'w') as f:
    json.dump(notebook_content, f, indent=1)
