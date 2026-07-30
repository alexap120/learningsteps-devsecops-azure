# Use a lightweight, official Python runtime as the base
FROM python:3.12-slim

# Set the working directory inside the container
WORKDIR /app

# Create a non-root system user for security (Least Privilege)
RUN useradd -u 10001 -m appuser

# Install essential system tools needed for database drivers
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libpq-dev \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements first to maximize Docker build caching
COPY api/requirements.txt ./api/

# Install the Python dependencies
RUN pip install --no-cache-dir -r api/requirements.txt

# Copy the actual application source code
COPY api/ ./api/

# Expose the internal port FastAPI runs on
EXPOSE 8000

# Set Python environment variables for container stability
ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1
ENV PYTHONPATH=/app/api

# Switch away from root to our restricted user
USER appuser

# Command to run the application using Uvicorn
CMD ["uvicorn", "api.main:app", "--host", "0.0.0.0", "--port", "8000"]
