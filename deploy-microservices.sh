#!/bin/bash

set -e # exits if an error is found

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_status() {
  echo -e "${BLUE}[INFO]${NC} $1"
}
print_success(){
  echo -e "${GREEN} [SUCCESS]${NC} $1"
}
print_error() {
  echo -e "${RED}[ERROR]${NC} $1"
}
print_warning() {
  echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_success "Deploying SMEs-platform microservice"

# Ensure namespace exists
# create namespace and configMaps
kubectl create namespace microservices --dry-run=client -o yaml | kubectl apply -f k8s/00-namespace-configMap.yml

print_success "$(pwd)"
# Deploy secrets: k8s/secrets.yml is optional (it is gitignored). Secrets can also be
# created directly with `kubectl create secret ...`.
if [ -f k8s/secrets.yml ]; then
  kubectl apply -f k8s/secrets.yml
fi

# Stop early if a secret the pods need is missing, instead of pods failing with
# CreateContainerConfigError later.
REQUIRED_SECRETS=(
  "postgres-config|DB_PASSWORD|<izak-postgres-password>"
  "app-secrets|DB_PASSWORD|<izak-postgres-password>"
  "auth-secrets|AUTH_SECRET_KEY|<your-jwt-secret>"
  "minio-secrets|MINIO_ROOT_USER|minioadmin"
  "service-secrets|JWT_SECRET|<same value as AUTH_SECRET_KEY>"
)
missing=0
for entry in "${REQUIRED_SECRETS[@]}"; do
  IFS='|' read -r secret key example <<< "$entry"
  if ! kubectl get secret "$secret" -n microservices >/dev/null 2>&1; then
    print_error "Missing secret '$secret' (key $key). Create it with:"
    if [ "$secret" = "minio-secrets" ]; then
      echo "  kubectl create secret generic minio-secrets -n microservices --from-literal=MINIO_ROOT_USER=minioadmin --from-literal=MINIO_ROOT_PASSWORD=\"\$(openssl rand -base64 24)\""
    else
      echo "  kubectl create secret generic $secret -n microservices --from-literal=$key='$example'"
    fi
    missing=1
  fi
done
if [ "$missing" -eq 1 ]; then
  print_error "Create the missing secrets above, then run this script again."
  exit 1
fi
print_success "All required secrets exist"

# Postgres runs on the host (Docker); this Service points pods at it
kubectl apply -f k8s/postgres-service.yml

# Kafka and MinIO run inside k3s (MinIO needs the minio-secrets Secret)
kubectl apply -f k8s/04-kafka.yml
kubectl apply -f k8s/05-minio.yml

# Deploy Config Server
print_success "Deploying Config Server..."
kubectl apply -f k8s/01-config-server.yml

# Wait for the config-server to start and testsdss if it was deployed successfully
print_success " Waiting for Config Server..."
#kubectl wait --for=condition=ready -n microservices pod -l app=config-server --timeout=120s
kubectl get pods -n microservices -l app=config-server

# Test Config Server
print_success "Config Server is ready!"
#kubectl exec -it deployment/config-server -n microservices -- \
#  curl -s http://localhost:8888/actuator/health

# Deploy discovery-server, gateway-service
# kubectl apply -f k8s/02-discovery-server.yml   # Eureka not used on k3s
kubectl apply -f k8s/03-gateway-service.yml


# Deploy the rest of the services/containers
kubectl apply -f k8s/100-auth-service.yml

# Wait for Auth Server
print_success " Waiting for Auth Server..."
#kubectl wait --for=condition=ready pod -l app=auth-service -n microservices --timeout=120s
kubectl get pods -n microservices -l app=auth-service

# Django projects
kubectl apply -f k8s/200-store-product-service.yml
kubectl apply -f k8s/201-order-service.yml

# Spring Boot services
kubectl apply -f k8s/101-payment-service.yml
kubectl apply -f k8s/102-notification-service.yml

# Expose the gateway on port 80 through Traefik (http://localhost/v1/api/...)
kubectl apply -f k8s/06-ingress.yml

# Show status
print_success ""
print_success " Deployment Status:"
kubectl get pods -n microservices -l app=config-server
# kubectl get pods -n microservices -l app=discovery-server
kubectl get pods -n microservices -l app=gateway-service
kubectl get pods -n microservices -l app=products-service
kubectl get pods -n microservices -l app=orders-service
kubectl get pods -n microservices -l app=payment-service
kubectl get pods -n microservices -l app=notification-service

#kubectl get svc -n microservices -l 'app in (config-server,auth-service)'

print_success ""
print_success "Access Services:"
print_success "  API (via Traefik): http://localhost/v1/api/   e.g. POST http://localhost/v1/api/auth/login"
print_success "  Config Server: kubectl port-forward -n microservices svc/config-server 8888:8888"
print_success "  Auth Server:   kubectl port-forward -n microservices svc/auth-service 8090:8090"
print_success ""
print_success "Test endpoints:"
print_success "  curl http://localhost:8888/auth-service/default"
print_success "  curl http://localhost:8090/actuator/health"
print_success "  curl http://localhost:8011/actuator/health"
print_success "  curl http://localhost:8012/actuator/health"
print_success "  curl http://localhost:8013/actuator/health"
print_success "  curl http://localhost:8014/actuator/health"