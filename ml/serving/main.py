from fastapi import FastAPI, HTTPException
import json
import urllib.request
import urllib.error

app = FastAPI(
    title="Olist AI Gateway",
    description="Routes requests from the containerized API to the native Windows llama.cpp server via host.containers.internal"
)

# The native host address mapped by Podman/Docker on Windows
NATIVE_LLM_URL = "http://172.20.10.10:10813/v1/chat/completions"
MODEL_NAME = "qwen2.5-coder-3b-instruct-q4_k_m.gguf"

def call_native_llm(system_prompt: str, user_prompt: str, max_tokens: int = 150) -> str:
    """Helper function to send a request to the native llama.cpp server using standard library."""
    payload = {
        "model": MODEL_NAME,
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": user_prompt}
        ],
        "temperature": 0.2,
        "max_tokens": max_tokens
    }
    
    data = json.dumps(payload).encode('utf-8')
    req = urllib.request.Request(
        NATIVE_LLM_URL,
        data=data,
        headers={'Content-Type': 'application/json'},
        method='POST'
    )
    
    try:
        with urllib.request.urlopen(req, timeout=120) as response:
            response_body = response.read().decode('utf-8')
            response_json = json.loads(response_body)
            # Extract the AI's reply
            return response_json['choices'][0]['message']['content'].strip()
    except urllib.error.URLError as e:
        if isinstance(e.reason, TimeoutError):
            raise HTTPException(status_code=504, detail="LLM Server timed out. Model is still processing.")
        raise HTTPException(
            status_code=502, 
            detail=f"Failed to connect to native LLM server at {NATIVE_LLM_URL}. Is llama-server.exe running? Error: {str(e)}"
        )
    except TimeoutError:
        raise HTTPException(status_code=504, detail="LLM Server timed out (took longer than 120s). The model might need more time or the host firewall is blocking port 8080.")
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.get("/")
def read_root():
    return {
        "status": "online", 
        "service": "Olist AI Gateway",
        "backend": "Native Windows llama.cpp (Vulkan)"
    }

@app.post("/ai/sentiment")
def predict_sentiment_ai(review_text: str):
    """
    Uses the native LLM to analyze the sentiment of a Portuguese or English customer review.
    """
    system_prompt = "You are an AI sentiment analyzer for a Brazilian E-commerce platform. Classify the user's review as POSITIVE, NEGATIVE, or NEUTRAL. Reply with exactly ONE word."
    
    sentiment = call_native_llm(system_prompt, review_text, max_tokens=10)
    
    return {
        "review_text": review_text,
        "sentiment_ai": sentiment,
        "model": MODEL_NAME
    }

@app.post("/ai/generate-response")
def generate_customer_response(complaint_text: str):
    """
    Uses the native LLM to draft a professional customer service email responding to a complaint.
    """
    system_prompt = "You are a professional customer service agent for Olist, a Brazilian e-commerce company. Write a polite, empathetic email to the customer apologizing for their issue and offering to help. Keep it under 4 sentences."
    
    draft_email = call_native_llm(system_prompt, complaint_text, max_tokens=200)
    
    return {
        "complaint": complaint_text,
        "draft_email": draft_email,
        "model": MODEL_NAME
    }

# Keep the old stub for backward compatibility if needed
@app.get("/predict/demand")
def predict_demand(category_id: str):
    import random
    predicted_volume = random.randint(50, 500)
    return {
        "category_id": category_id,
        "predicted_order_volume": predicted_volume,
        "confidence": 0.85,
        "note": "This is still a stub."
    }
