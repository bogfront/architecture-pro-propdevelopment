#!/bin/bash
# Скрипт создания ролей Kubernetes для PropDevelopment
# Создаёт ClusterRole и Role для каждой группы пользователей

set -e

echo "=== Создание ролей Kubernetes (PropDevelopment) ==="

# ─────────────────────────────────────────────────────────────────────────────
# 1. CLUSTER-ADMIN-ROLE — привилегированный администратор (DevOps)
#    Примечание: используем встроенную ClusterRole cluster-admin
#    Создаём дополнительную роль для явного документирования
# ─────────────────────────────────────────────────────────────────────────────
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: propdevelopment-cluster-admin
  labels:
    app: propdevelopment-rbac
    role-type: privileged
rules:
- apiGroups: ["*"]
  resources: ["*"]
  verbs: ["*"]
EOF
echo "✓ ClusterRole propdevelopment-cluster-admin создана"

# ─────────────────────────────────────────────────────────────────────────────
# 2. SECURITY-ADMIN-ROLE — специалист по ИБ (только чтение + аудит)
# ─────────────────────────────────────────────────────────────────────────────
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: propdevelopment-security-admin
  labels:
    app: propdevelopment-rbac
    role-type: security
rules:
# Чтение всех ресурсов для аудита безопасности
- apiGroups: [""]
  resources: ["pods", "secrets", "configmaps", "serviceaccounts", "services",
              "namespaces", "nodes", "events", "endpoints", "persistentvolumes",
              "persistentvolumeclaims"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["apps"]
  resources: ["deployments", "replicasets", "statefulsets", "daemonsets"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["rbac.authorization.k8s.io"]
  resources: ["roles", "rolebindings", "clusterroles", "clusterrolebindings"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["networking.k8s.io"]
  resources: ["networkpolicies", "ingresses"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["policy"]
  resources: ["podsecuritypolicies", "poddisruptionbudgets"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["audit.k8s.io"]
  resources: ["*"]
  verbs: ["get", "list", "watch"]
EOF
echo "✓ ClusterRole propdevelopment-security-admin создана"

# ─────────────────────────────────────────────────────────────────────────────
# 3. DEVELOPER-ROLE — разработчик (создание и управление в своём namespace)
#    Применяется как Role (не ClusterRole) в конкретном namespace
# ─────────────────────────────────────────────────────────────────────────────

# Создаём namespace для доменов (если не существуют)
for NS in sales tenant finance data smarthome; do
  kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f - 2>/dev/null || true
done

# Role для разработчиков применяется в каждом домен-namespace
for NS in sales tenant finance data smarthome; do
  cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: propdevelopment-developer
  namespace: ${NS}
  labels:
    app: propdevelopment-rbac
    role-type: developer
rules:
- apiGroups: [""]
  resources: ["pods", "pods/log", "services", "configmaps", "endpoints",
              "persistentvolumeclaims", "events"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: [""]
  resources: ["secrets"]
  verbs: ["get", "list"]
- apiGroups: ["apps"]
  resources: ["deployments", "replicasets", "statefulsets"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: ["networking.k8s.io"]
  resources: ["ingresses"]
  verbs: ["get", "list", "watch", "create", "update", "patch"]
- apiGroups: ["autoscaling"]
  resources: ["horizontalpodautoscalers"]
  verbs: ["get", "list", "watch", "create", "update", "patch"]
EOF
  echo "✓ Role propdevelopment-developer создана в namespace ${NS}"
done

# ─────────────────────────────────────────────────────────────────────────────
# 4. OPS-ENGINEER-ROLE — инженер по эксплуатации (мониторинг + диагностика)
# ─────────────────────────────────────────────────────────────────────────────
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: propdevelopment-ops-engineer
  labels:
    app: propdevelopment-rbac
    role-type: operations
rules:
# Чтение всего (мониторинг)
- apiGroups: [""]
  resources: ["pods", "services", "configmaps", "endpoints", "events",
              "namespaces", "nodes", "persistentvolumes", "persistentvolumeclaims"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["apps"]
  resources: ["deployments", "replicasets", "statefulsets", "daemonsets"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["networking.k8s.io"]
  resources: ["ingresses", "networkpolicies"]
  verbs: ["get", "list", "watch"]
# Диагностика — exec и port-forward в поды
- apiGroups: [""]
  resources: ["pods/exec", "pods/portforward", "pods/log"]
  verbs: ["create", "get"]
# Создание отладочных подов
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["create", "delete"]
EOF
echo "✓ ClusterRole propdevelopment-ops-engineer создана"

# ─────────────────────────────────────────────────────────────────────────────
# 5. READONLY-ROLE — только просмотр (операционные менеджеры)
# ─────────────────────────────────────────────────────────────────────────────
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: propdevelopment-readonly
  labels:
    app: propdevelopment-rbac
    role-type: readonly
rules:
- apiGroups: [""]
  resources: ["pods", "services", "configmaps", "endpoints", "events",
              "namespaces", "persistentvolumeclaims"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["apps"]
  resources: ["deployments", "replicasets", "statefulsets"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["networking.k8s.io"]
  resources: ["ingresses"]
  verbs: ["get", "list", "watch"]
EOF
echo "✓ ClusterRole propdevelopment-readonly создана"

# ─────────────────────────────────────────────────────────────────────────────
# 6. NAMESPACE-CONFIGURATOR-ROLE — конфигуратор namespace (ведущие разработчики)
# ─────────────────────────────────────────────────────────────────────────────
for NS in sales tenant finance data smarthome; do
  cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: propdevelopment-configurator
  namespace: ${NS}
  labels:
    app: propdevelopment-rbac
    role-type: configurator
rules:
- apiGroups: [""]
  resources: ["pods", "services", "configmaps", "endpoints",
              "persistentvolumeclaims", "serviceaccounts"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: ["apps"]
  resources: ["deployments", "replicasets", "statefulsets", "daemonsets"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: ["networking.k8s.io"]
  resources: ["ingresses", "networkpolicies"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: ["autoscaling"]
  resources: ["horizontalpodautoscalers"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: ["policy"]
  resources: ["poddisruptionbudgets"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
# Только чтение секретов
- apiGroups: [""]
  resources: ["secrets"]
  verbs: ["get", "list"]
EOF
  echo "✓ Role propdevelopment-configurator создана в namespace ${NS}"
done

echo ""
echo "=== Все роли созданы ==="
kubectl get clusterroles | grep propdevelopment || true
echo ""
for NS in sales tenant finance data smarthome; do
  echo "Roles в namespace ${NS}:"
  kubectl get roles -n "$NS" | grep propdevelopment || true
done
