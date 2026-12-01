#!/bin/bash
set -e

REGISTRY="localhost:5000"
REGISTRY_CONTAINER="registry"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Current directory: $(pwd)"
echo -e "${GREEN}Registry: $REGISTRY${NC}"

# Make sure the local Docker registry is running, otherwise `docker push` fails
# with "dial tcp [::1]:5000: connect: connection refused".
ensure_registry(){
  if docker ps --format '{{.Names}}' | grep -qx "$REGISTRY_CONTAINER"; then
    echo -e "${GREEN}Local registry '$REGISTRY_CONTAINER' is running${NC}"
  elif docker ps -a --format '{{.Names}}' | grep -qx "$REGISTRY_CONTAINER"; then
    echo -e "${YELLOW}Starting existing registry container '$REGISTRY_CONTAINER'${NC}"
    docker start "$REGISTRY_CONTAINER"
  else
    echo -e "${YELLOW}Creating local registry container '$REGISTRY_CONTAINER' on port 5000${NC}"
    docker run -d --restart=always -p 5000:5000 --name "$REGISTRY_CONTAINER" registry:2
  fi
  # Wait until the registry answers
  for _ in $(seq 1 15); do
    curl -sf "http://$REGISTRY/v2/" >/dev/null && return 0
    sleep 1
  done
  echo -e "${RED}Registry at $REGISTRY did not become ready${NC}"
  exit 1
}

# Format: "image-name:directory"  (directory is relative to services/ or django_microservices/)
SPRING_SERVICES=(
  "config-server:config-server"
  # "discovery-server:discovery-server"
  "gateway-server:gateway"
  "auth-service:auth-service"
  "notification-server:notification-service"
  "payment-server:payment-service"
)
DJANGO_SERVICES=(
  "products-service:products_service"
  "orders-server:orders_service"
)

build_spring_service(){
  local image=$1
  local dir="services/$2"

  echo -e "${GREEN}Building $image (Spring Boot) from $dir${NC}"
  # Subshell so the cd never leaks into the next iteration
  (
    cd "$dir"
    mvn clean package -DskipTests
    if ! ls target/*.jar 1>/dev/null 2>&1; then
      echo -e "${RED}No jar found in $dir/target${NC}"
      exit 1
    fi
    docker build -t "$REGISTRY/$image:latest" .
    docker push "$REGISTRY/$image:latest"
  )
  echo -e "${GREEN}Built and pushed $image${NC}"
}

build_django_service(){
  local image=$1
  local dir="django_microservices/$2"

  echo -e "${GREEN}Building $image (Django) from $dir${NC}"
  # Build context is the project root so the Dockerfile can reach
  # django_microservices/requirements.txt and django_microservices/common
  docker build -f "$dir/Dockerfile" -t "$REGISTRY/$image:latest" .
  docker push "$REGISTRY/$image:latest"
  echo -e "${GREEN}Built and pushed $image${NC}"
}

ensure_registry

for entry in "${SPRING_SERVICES[@]}"; do
  build_spring_service "${entry%%:*}" "${entry#*:}"
done

for entry in "${DJANGO_SERVICES[@]}"; do
  build_django_service "${entry%%:*}" "${entry#*:}"
done

echo -e "${GREEN}ALL MICROSERVICES BUILT AND PUSHED TO $REGISTRY SUCCESSFULLY${NC}"
