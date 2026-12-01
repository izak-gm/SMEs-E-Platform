# Build from the project root so the shared requirements.txt and the
# django_microservices.common package are inside the build context:
#   docker build -f django_microservices/products_service/Dockerfile -t <image> .
FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PYTHONPATH=/app \
    DJANGO_SETTINGS_MODULE=products_service.settings

WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    libpq-dev \
    && rm -rf /var/lib/apt/lists/*

# Shared requirements for all Django services
COPY django_microservices/requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir -r /app/requirements.txt

# Keep the django_microservices package layout so
# "from django_microservices.common..." imports keep working
COPY django_microservices/__init__.py /app/django_microservices/__init__.py
COPY django_microservices/common /app/django_microservices/common
COPY django_microservices/products_service /app/django_microservices/products_service

WORKDIR /app/django_microservices/products_service

RUN useradd -m -s /bin/bash django && chown -R django:django /app
USER django

EXPOSE 8012

CMD ["gunicorn", "--bind", "0.0.0.0:8012", "products_service.wsgi:application"]
