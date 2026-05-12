FROM python:3.10-slim

# Install Java (required for PySpark) and basic utilities
RUN apt-get update && apt-get install -y \
    default-jre-headless \
    curl \
    git \
    && rm -rf /var/lib/apt/lists/*

ENV JAVA_HOME=/usr/lib/jvm/default-java

# Setup non-root user (matching Jupyter standard)
RUN useradd -m -s /bin/bash jovyan
USER jovyan
WORKDIR /home/jovyan/work

# Add local bin to PATH
ENV PATH="/home/jovyan/.local/bin:${PATH}"

# Install core data science packages and PySpark
RUN pip install --no-cache-dir \
    jupyterlab \
    pyspark==3.4.1 \
    mlflow \
    pandas \
    numpy \
    scikit-learn \
    matplotlib \
    seaborn

# Install PyTorch with DirectML backend for AMD GPU support in WSL2
RUN pip install --no-cache-dir torch torchvision torchaudio torch-directml

EXPOSE 8888

# Start JupyterLab
CMD ["jupyter", "lab", "--ip=0.0.0.0", "--port=8888", "--no-browser", "--NotebookApp.token='olist'"]
