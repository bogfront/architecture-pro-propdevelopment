#!/bin/bash
# Скрипт развёртывания четырёх сервисов для задания 5 (PropDevelopment)
# Создаёт поды с метками, соответствующими ролям сервисов

set -e

echo "=== Развёртывание сервисов PropDevelopment в Kubernetes ==="

NAMESPACE="propdevelopment-app"

# Создаём namespace
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
echo "✓ Namespace $NAMESPACE создан/существует"

# Переключаемся на нужный namespace
kubectl config set-context --current --namespace="$NAMESPACE"

# Разворачиваем 4 сервиса с метками
kubectl run front-end-app \
  --image=nginx \
  --labels role=front-end \
  --expose \
  --port 80 \
  --namespace "$NAMESPACE" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "✓ Сервис front-end-app (role=front-end) развёрнут"

kubectl run back-end-api-app \
  --image=nginx \
  --labels role=back-end-api \
  --expose \
  --port 80 \
  --namespace "$NAMESPACE" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "✓ Сервис back-end-api-app (role=back-end-api) развёрнут"

kubectl run admin-front-end-app \
  --image=nginx \
  --labels role=admin-front-end \
  --expose \
  --port 80 \
  --namespace "$NAMESPACE" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "✓ Сервис admin-front-end-app (role=admin-front-end) развёрнут"

kubectl run admin-back-end-api-app \
  --image=nginx \
  --labels role=admin-back-end-api \
  --expose \
  --port 80 \
  --namespace "$NAMESPACE" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "✓ Сервис admin-back-end-api-app (role=admin-back-end-api) развёрнут"

echo ""
echo "=== Все сервисы развёрнуты ==="
kubectl get pods -n "$NAMESPACE" --show-labels
echo ""
kubectl get services -n "$NAMESPACE"
