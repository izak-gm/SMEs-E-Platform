#!/bin/bash
# Import the locally built Docker images straight into k3s's containerd,
# so pods can start without pulling from the localhost:5000 registry.
#
# Usage:
#   ./import-images-k3s.sh                         # import all images
#   ./import-images-k3s.sh auth-service gateway-server   # import only these
#   ./import-images-k3s.sh --restart               # import all, then restart their pods
#
# Run ./build-all-dockerfile.sh first so the images exist in Docker.
# Needs sudo: k3s's containerd socket is owned by root.
set -e

REGISTRY="localhost:5000"
NAMESPACE="microservices"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Format: "image-name:deployment-name" (image names match build-all-dockerfile.sh,
# deployment names match the k8s/ manifests)
IMAGES=(
  "config-server:config-server"
  # "discovery-server:discovery-server"   # Eureka not used on k3s
  "gateway-server:gateway-service"
  "auth-service:auth-service"
  "notification-server:notification-service"
  "payment-server:payment-service"
  "products-service:products-service"
  "orders-server:orders-service"
)

RESTART=false
SELECTED=()
for arg in "$@"; do
  case "$arg" in
    --restart) RESTART=true ;;
    -h|--help) sed -n 2,11p "$0"; exit 0 ;;
    *) SELECTED+=("$arg") ;;
  esac
done

is_selected(){
  [ ${#SELECTED[@]} -eq 0 ] && return 0
  local name
  for name in "${SELECTED[@]}"; do [ "$name" = "$1" ] && return 0; done
  return 1
}

# Ask for the sudo password once, up front
sudo -v

imported=()
failed=()
for entry in "${IMAGES[@]}"; do
  image_name="${entry%%:*}"
  deployment="${entry#*:}"
  is_selected "$image_name" || continue

  image="$REGISTRY/$image_name:latest"
  if ! docker image inspect "$image" >/dev/null 2>&1; then
    echo -e "${YELLOW}[SKIP]${NC} $image not found in Docker. Build it first."
    failed+=("$image_name")
    continue
  fi

  echo -e "${GREEN}[IMPORT]${NC} $image"
  if docker save "$image" | sudo k3s ctr images import -; then
    imported+=("$image_name:$deployment")
  else
    echo -e "${RED}[ERROR]${NC} Import failed for $image"
    failed+=("$image_name")
  fi
done

# Pods keep running the old image until they restart, because the tag is still :latest
if $RESTART && [ ${#imported[@]} -gt 0 ]; then
  for entry in "${imported[@]}"; do
    deployment="${entry#*:}"
    if kubectl get deployment "$deployment" -n "$NAMESPACE" >/dev/null 2>&1; then
      echo -e "${GREEN}[RESTART]${NC} deployment/$deployment"
      kubectl rollout restart deployment "$deployment" -n "$NAMESPACE"
    else
      echo -e "${YELLOW}[SKIP]${NC} deployment/$deployment is not deployed yet"
    fi
  done
fi

echo
echo -e "${GREEN}Images now in k3s:${NC}"
sudo k3s ctr images ls -q | grep "^$REGISTRY/" || echo "  (none)"

if [ ${#failed[@]} -gt 0 ]; then
  echo -e "${RED}Not imported: ${failed[*]}${NC}"
  exit 1
fi
echo -e "${GREEN}Imported ${#imported[@]} image(s) into k3s${NC}"
