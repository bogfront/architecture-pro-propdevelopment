#!/bin/bash
# Проверка работы PodSecurity Admission и OPA Gatekeeper

set -e

echo "=== Установка OPA Gatekeeper ==="
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/release-3.14/deploy/gatekeeper.yaml
echo "Ожидание готовности Gatekeeper..."
kubectl wait --for=condition=Ready pod -l control-plane=controller-manager \
  -n gatekeeper-system --timeout=120s

echo ""
echo "=== Применение namespace с PodSecurity ==="
kubectl apply -f ../01-create-namespace.yaml

echo ""
echo "=== Применение Constraint Templates ==="
kubectl apply -f ../gatekeeper/constraint-templates/privileged.yaml
kubectl apply -f ../gatekeeper/constraint-templates/hostpath.yaml
kubectl apply -f ../gatekeeper/constraint-templates/runasnonroot.yaml
echo "Ожидание синхронизации CRD..."
sleep 10

echo ""
echo "=== Применение Constraints ==="
kubectl apply -f ../gatekeeper/constraints/privileged.yaml
kubectl apply -f ../gatekeeper/constraints/hostpath.yaml
kubectl apply -f ../gatekeeper/constraints/runasnonroot.yaml

echo ""
echo "=== ТЕСТ 1: Небезопасные поды должны быть ОТКЛОНЕНЫ ==="
echo "--- 01-privileged-pod.yaml (privileged: true) ---"
kubectl apply -f ../insecure-manifests/01-privileged-pod.yaml && \
  echo "FAIL: под должен был быть отклонён!" || \
  echo "PASS: под отклонён admission controller"

echo "--- 02-hostpath-pod.yaml (hostPath volume) ---"
kubectl apply -f ../insecure-manifests/02-hostpath-pod.yaml && \
  echo "FAIL: под должен был быть отклонён!" || \
  echo "PASS: под отклонён admission controller"

echo "--- 03-root-user-pod.yaml (runAsUser: 0) ---"
kubectl apply -f ../insecure-manifests/03-root-user-pod.yaml && \
  echo "FAIL: под должен был быть отклонён!" || \
  echo "PASS: под отклонён admission controller"

echo ""
echo "=== ТЕСТ 2: Безопасные поды должны быть ПРИНЯТЫ ==="
echo "--- 01-secure.yaml ---"
kubectl apply -f ../secure-manifests/01-secure.yaml && \
  echo "PASS: безопасный под принят" || \
  echo "FAIL: безопасный под отклонён (проверьте конфигурацию)"

echo "--- 02-secure.yaml ---"
kubectl apply -f ../secure-manifests/02-secure.yaml && \
  echo "PASS: безопасный под принят" || \
  echo "FAIL: безопасный под отклонён"

echo "--- 03-secure.yaml ---"
kubectl apply -f ../secure-manifests/03-secure.yaml && \
  echo "PASS: безопасный под принят" || \
  echo "FAIL: безопасный под отклонён"

echo ""
echo "=== Статус Gatekeeper Constraints ==="
kubectl get constraints

echo ""
echo "=== Нарушения, зафиксированные Gatekeeper ==="
kubectl get k8snoprivilegedcontainers no-privileged-containers -o jsonpath='{.status.violations}' | jq . || true
kubectl get k8snohostpath no-hostpath-volumes -o jsonpath='{.status.violations}' | jq . || true
kubectl get k8srunasnonroot require-run-as-non-root -o jsonpath='{.status.violations}' | jq . || true

echo ""
echo "=== Проверка завершена ==="
