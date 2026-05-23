# Phase 8: AI Layer (Native Llama.cpp Integration)

This phase introduces a cutting-edge, hybrid AI architecture. Because running LLMs inside WSL2/Podman incurs heavy virtualization overhead and blocks direct access to your AMD Radeon R7 M340 GPU, we will run the `llama.cpp` inference engine **natively on your Windows Host** via Vulkan, while keeping the FastAPI router containerized.

## User Review Required

> [!IMPORTANT]
> Because `llama.cpp` will run natively on Windows, your terminal will need internet access to download the pre-compiled binaries and the 2.2GB AI model. Please confirm if your network allows direct downloads from GitHub and HuggingFace, or if we need to use a specific proxy/VPN setup.

## Proposed Changes

### Component 1: Native Llama.cpp Server (Windows)

#### [NEW] [scripts/start_llama_server.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/start_llama_server.ps1)
A new PowerShell automation script that will:
1.  **Download Engine:** Fetch the latest `llama.cpp` Windows Vulkan binaries from GitHub if they do not exist locally in `c:\Users\Omar Aly\Downloads\DPro\bin`.
2.  **Download Model:** Fetch the highly efficient `Qwen2.5-Coder-3B-Instruct-Q4_K_M.gguf` (approx 2.2GB) from HuggingFace to the local disk.
3.  **Launch Server:** Execute `llama-server.exe` natively on port `8080` bound to `0.0.0.0`, ensuring all 99 layers are offloaded to your AMD GPU (`-ngl 99`).

### Component 2: The Dockerized ML Router (FastAPI)

#### [MODIFY] [ml/serving/main.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/ml/serving/main.py)
We will refactor the existing Python FastAPI application. It will transition from generating "stub" random numbers to acting as a lightweight gateway.
*   **Target Modification:** We will replace the dummy functions with `requests.post()` calls targeting `http://host.containers.internal:8080/v1/chat/completions`. (Podman automatically routes `host.containers.internal` back out of the container to your Windows Host).
*   **New Endpoints:**
    *   `/predict/sentiment_ai`: Feeds customer review text to the LLM to output pure JSON `{"sentiment": "Positive/Negative"}`.
    *   `/generate/response`: Prompts the LLM to draft a professional customer service email responding to a specific order complaint.

## Verification Plan

### Automated Tests
1.  We will run `.\scripts\start_llama_server.ps1` natively in PowerShell and verify that `llama-server.exe` binds successfully to port 8080 and detects the Vulkan GPU.
2.  We will start the Dockerized `ml-api` container via `podman start olist-ml-api` (or via compose).

### Manual Verification
1.  Open the browser to `http://localhost:8000/docs` (FastAPI Swagger UI).
2.  Execute the `/predict/sentiment_ai` endpoint with a test string like *"My order was late and damaged!"*
3.  Verify that the containerized API successfully routes the traffic to the Windows native LLM, generates the response, and returns the JSON payload back to the browser.
