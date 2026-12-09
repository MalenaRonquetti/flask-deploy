# Image voor flask_app_login (HTTPS op poort 5555)
ARG BASE_IMAGE=python:3.12-slim
FROM ${BASE_IMAGE}
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY static ./static/
COPY templates ./templates/
COPY flask_app_login.py .
# De database komt op een volume (zie deploy_docker.sh: -v .../login_db:/data)
ENV DB_PATH=/data/user.db
RUN mkdir -p /data
EXPOSE 5555
CMD ["python", "flask_app_login.py"]
