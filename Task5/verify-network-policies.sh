#!/bin/bash
# Скрипт проверки сетевых политик для задания 5 (PropDevelopment)
# Проверяет: разрешённые пары (front-end<->back-end-api, admin-front-end<->admin-back-end-api)
# и запрещённые пары (cross-zone трафик)

NAMESPACE="propdevelopment-app"

echo "=== Применение сетевых политик ==="
kubectl apply -f non-admin-api-allow.yaml

echo ""
echo "=== Ожидание готовности подов ==="
kubectl wait --for=condition=Ready pod/front-end-app -n "$NAMESPACE" --timeout=60s
kubectl wait --for=condition=Ready pod/back-end-api-app -n "$NAMESPACE" --timeout=60s
kubectl wait --for=condition=Ready pod/admin-front-end-app -n "$NAMESPACE" --timeout=60s
kubectl wait --for=condition=Ready pod/admin-back-end-api-app -n "$NAMESPACE" --timeout=60s

echo ""
echo "=== Текущие сетевые политики ==="
kubectl get networkpolicies -n "$NAMESPACE"

echo ""
echo "=== ТЕСТ 1: front-end → back-end-api (должен ПРОЙТИ) ==="
kubectl run test-$RANDOM \
  --rm -i -t \
  --image=alpine \
  --namespace "$NAMESPACE" \
  --labels role=front-end \
  --restart=Never \
  -- sh -c "wget -qO- --timeout=2 http://back-end-api-app && echo 'PASS: front-end может обратиться к back-end-api' || echo 'FAIL'"

echo ""
echo "=== ТЕСТ 2: admin-front-end → admin-back-end-api (должен ПРОЙТИ) ==="
kubectl run test-$RANDOM \
  --rm -i -t \
  --image=alpine \
  --namespace "$NAMESPACE" \
  --labels role=admin-front-end \
  --restart=Never \
  -- sh -c "wget -qO- --timeout=2 http://admin-back-end-api-app && echo 'PASS: admin-front-end может обратиться к admin-back-end-api' || echo 'FAIL'"

echo ""
echo "=== ТЕСТ 3: front-end → admin-back-end-api (должен ЗАБЛОКИРОВАТЬ) ==="
kubectl run test-$RANDOM \
  --rm -i -t \
  --image=alpine \
  --namespace "$NAMESPACE" \
  --labels role=front-end \
  --restart=Never \
  -- sh -c "wget -qO- --timeout=2 http://admin-back-end-api-app && echo 'FAIL: трафик не должен проходить!' || echo 'PASS: трафик заблокирован'"

echo ""
echo "=== ТЕСТ 4: admin-front-end → back-end-api (должен ЗАБЛОКИРОВАТЬ) ==="
kubectl run test-$RANDOM \
  --rm -i -t \
  --image=alpine \
  --namespace "$NAMESPACE" \
  --labels role=admin-front-end \
  --restart=Never \
  -- sh -c "wget -qO- --timeout=2 http://back-end-api-app && echo 'FAIL: трафик не должен проходить!' || echo 'PASS: трафик заблокирован'"

echo ""
echo "=== ТЕСТ 5: без метки → любой сервис (должен ЗАБЛОКИРОВАТЬ) ==="
kubectl run test-$RANDOM \
  --rm -i -t \
  --image=alpine \
  --namespace "$NAMESPACE" \
  --restart=Never \
  -- sh -c "wget -qO- --timeout=2 http://back-end-api-app && echo 'FAIL: трафик не должен проходить!' || echo 'PASS: трафик заблокирован (нет разрешённой метки)'"

echo ""
echo "=== Проверка завершена ==="
