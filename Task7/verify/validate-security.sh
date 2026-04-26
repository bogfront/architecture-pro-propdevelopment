#!/bin/bash
# Скрипт проверки соответствия безопасности подов в namespace audit-zone

NAMESPACE="audit-zone"

echo "=== Аудит безопасности подов в namespace: $NAMESPACE ==="
echo ""

# Проверяем наличие namespace
if ! kubectl get namespace "$NAMESPACE" &>/dev/null; then
  echo "ERROR: Namespace $NAMESPACE не найден. Создайте его командой:"
  echo "  kubectl apply -f ../01-create-namespace.yaml"
  exit 1
fi

echo "=== 1. Метки PodSecurity на namespace ==="
kubectl get namespace "$NAMESPACE" -o jsonpath='{.metadata.labels}' | jq . || \
  kubectl get namespace "$NAMESPACE" --show-labels

echo ""
echo "=== 2. Работающие поды в namespace ==="
kubectl get pods -n "$NAMESPACE" -o wide

echo ""
echo "=== 3. Проверка privileged контейнеров ==="
PRIVILEGED=$(kubectl get pods -n "$NAMESPACE" -o json | \
  jq '[.items[] | .spec.containers[] | select(.securityContext.privileged == true) | .name]')
if [ "$PRIVILEGED" = "[]" ] || [ -z "$PRIVILEGED" ]; then
  echo "PASS: Нет контейнеров с privileged: true"
else
  echo "FAIL: Найдены privileged контейнеры: $PRIVILEGED"
fi

echo ""
echo "=== 4. Проверка runAsNonRoot ==="
ROOT_CONTAINERS=$(kubectl get pods -n "$NAMESPACE" -o json | \
  jq '[.items[] | .spec.containers[] | select((.securityContext.runAsNonRoot != true) or (.securityContext.runAsUser == 0)) | .name]')
if [ "$ROOT_CONTAINERS" = "[]" ] || [ -z "$ROOT_CONTAINERS" ]; then
  echo "PASS: Все контейнеры используют non-root пользователя"
else
  echo "WARN: Контейнеры без явного runAsNonRoot: $ROOT_CONTAINERS"
fi

echo ""
echo "=== 5. Проверка readOnlyRootFilesystem ==="
RW_CONTAINERS=$(kubectl get pods -n "$NAMESPACE" -o json | \
  jq '[.items[] | .spec.containers[] | select(.securityContext.readOnlyRootFilesystem != true) | .name]')
if [ "$RW_CONTAINERS" = "[]" ] || [ -z "$RW_CONTAINERS" ]; then
  echo "PASS: Все контейнеры используют readOnlyRootFilesystem: true"
else
  echo "WARN: Контейнеры без readOnlyRootFilesystem: $RW_CONTAINERS"
fi

echo ""
echo "=== 6. Проверка hostPath volumes ==="
HOSTPATH_PODS=$(kubectl get pods -n "$NAMESPACE" -o json | \
  jq '[.items[] | select(.spec.volumes[]?.hostPath) | .metadata.name]')
if [ "$HOSTPATH_PODS" = "[]" ] || [ -z "$HOSTPATH_PODS" ]; then
  echo "PASS: Нет подов с hostPath volumes"
else
  echo "FAIL: Поды с hostPath: $HOSTPATH_PODS"
fi

echo ""
echo "=== 7. Статус OPA Gatekeeper Constraints ==="
if kubectl api-resources | grep -q "constraints.gatekeeper.sh"; then
  kubectl get constraints 2>/dev/null || echo "Constraints не найдены"
else
  echo "OPA Gatekeeper не установлен"
fi

echo ""
echo "=== 8. События PodSecurity Admission (нарушения) ==="
kubectl get events -n "$NAMESPACE" \
  --field-selector reason=FailedCreate \
  --sort-by='.lastTimestamp' 2>/dev/null | tail -20 || echo "Нет событий об отказах"

echo ""
echo "=== Аудит завершён ==="
