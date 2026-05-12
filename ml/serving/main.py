from fastapi import FastAPI
import random

app = FastAPI(title="Olist Prediction API")

@app.get("/")
def read_root():
    return {"status": "online", "model": "DemandForecaster-v1"}

@app.get("/predict/demand")
def predict_demand(category_id: str):
    # This is a stub for the ML model
    # In a real scenario, this would load a model from MLflow
    predicted_volume = random.randint(50, 500)
    return {
        "category_id": category_id,
        "predicted_order_volume": predicted_volume,
        "confidence": 0.85
    }

@app.get("/predict/sentiment")
def predict_sentiment(review_text: str):
    # This is a stub for the Sentiment Analysis model
    sentiment = "Positive" if "good" in review_text.lower() or "great" in review_text.lower() else "Negative"
    return {
        "review_text": review_text,
        "sentiment": sentiment,
        "model": "SentimentClassifier-v1"
    }
