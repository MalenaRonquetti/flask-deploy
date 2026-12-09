# Image voor flask_app (poort 5050)
ARG BASE_IMAGE=python:3.12-slim
FROM ${BASE_IMAGE}
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY static ./static/
COPY templates ./templates/
COPY flask_app.py .
EXPOSE 5050
CMD ["python", "flask_app.py"]
