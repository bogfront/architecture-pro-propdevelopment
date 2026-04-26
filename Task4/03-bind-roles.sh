#!/bin/bash
# Скрипт привязки пользователей к ролям Kubernetes (PropDevelopment)
# Связывает пользователей/группы с ролями через RoleBinding и ClusterRoleBinding

set -e

echo "=== Привязка ролей Kubernetes (PropDevelopment) ==="

# ─────────────────────────────────────────────────────────────────────────────
# 1. DevOps-инженер → cluster-admin (ClusterRoleBinding)
# ─────────────────────────────────────────────────────────────────────────────
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: propdevelopment-devops-cluster-admin
  labels:
    app: propdevelopment-rbac
subjects:
# Группа cluster-admins (все DevOps-инженеры)
- kind: Group
  name: cluster-admins
  apiGroup: rbac.authorization.k8s.io
# Конкретный пользователь
- kind: User
  name: devops-engineer
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: propdevelopment-cluster-admin
  apiGroup: rbac.authorization.k8s.io
EOF
echo "✓ devops-engineer → propdevelopment-cluster-admin (cluster-wide)"

# ─────────────────────────────────────────────────────────────────────────────
# 2. Специалист по ИБ → security-admin (ClusterRoleBinding)
# ─────────────────────────────────────────────────────────────────────────────
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: propdevelopment-security-admin-binding
  labels:
    app: propdevelopment-rbac
subjects:
- kind: Group
  name: security-admins
  apiGroup: rbac.authorization.k8s.io
- kind: User
  name: security-specialist
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: propdevelopment-security-admin
  apiGroup: rbac.authorization.k8s.io
EOF
echo "✓ security-specialist → propdevelopment-security-admin (cluster-wide, read-only)"

# ─────────────────────────────────────────────────────────────────────────────
# 3. Разработчики → developer-role (RoleBinding в конкретных namespace)
# ─────────────────────────────────────────────────────────────────────────────

# Разработчик домена Продажи — только namespace sales
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: propdevelopment-developer-sales-binding
  namespace: sales
  labels:
    app: propdevelopment-rbac
subjects:
- kind: Group
  name: developers
  apiGroup: rbac.authorization.k8s.io
- kind: User
  name: developer-sales
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: propdevelopment-developer
  apiGroup: rbac.authorization.k8s.io
EOF
echo "✓ developer-sales → propdevelopment-developer (namespace: sales)"

# Разработчик домена ЖКУ — только namespace tenant
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: propdevelopment-developer-tenant-binding
  namespace: tenant
  labels:
    app: propdevelopment-rbac
subjects:
- kind: User
  name: developer-tenant
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: propdevelopment-developer
  apiGroup: rbac.authorization.k8s.io
EOF
echo "✓ developer-tenant → propdevelopment-developer (namespace: tenant)"

# ─────────────────────────────────────────────────────────────────────────────
# 4. Инженер по эксплуатации → ops-engineer (ClusterRoleBinding)
# ─────────────────────────────────────────────────────────────────────────────
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: propdevelopment-ops-engineer-binding
  labels:
    app: propdevelopment-rbac
subjects:
- kind: Group
  name: ops-engineers
  apiGroup: rbac.authorization.k8s.io
- kind: User
  name: ops-engineer-1
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: propdevelopment-ops-engineer
  apiGroup: rbac.authorization.k8s.io
EOF
echo "✓ ops-engineer-1 → propdevelopment-ops-engineer (cluster-wide)"

# ─────────────────────────────────────────────────────────────────────────────
# 5. Операционный менеджер → readonly (ClusterRoleBinding)
# ─────────────────────────────────────────────────────────────────────────────
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: propdevelopment-readonly-binding
  labels:
    app: propdevelopment-rbac
subjects:
- kind: Group
  name: readonly-users
  apiGroup: rbac.authorization.k8s.io
- kind: User
  name: ops-manager-1
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: propdevelopment-readonly
  apiGroup: rbac.authorization.k8s.io
EOF
echo "✓ ops-manager-1 → propdevelopment-readonly (cluster-wide, view only)"

# ─────────────────────────────────────────────────────────────────────────────
# 6. Ведущий разработчик → configurator (RoleBinding в нескольких namespace)
# ─────────────────────────────────────────────────────────────────────────────
for NS in sales tenant finance data smarthome; do
  cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: propdevelopment-configurator-binding
  namespace: ${NS}
  labels:
    app: propdevelopment-rbac
subjects:
- kind: Group
  name: configurators
  apiGroup: rbac.authorization.k8s.io
- kind: User
  name: lead-developer
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: propdevelopment-configurator
  apiGroup: rbac.authorization.k8s.io
EOF
  echo "✓ lead-developer → propdevelopment-configurator (namespace: ${NS})"
done

echo ""
echo "=== Все привязки ролей созданы ==="
echo ""
echo "ClusterRoleBindings:"
kubectl get clusterrolebindings | grep propdevelopment || true
echo ""
echo "RoleBindings по namespace:"
for NS in sales tenant finance data smarthome; do
  echo "  Namespace ${NS}:"
  kubectl get rolebindings -n "$NS" | grep propdevelopment || true
done

echo ""
echo "=== Проверка доступа ==="
echo "Проверка: может ли devops-engineer удалить namespace?"
kubectl auth can-i delete namespaces --as=devops-engineer || true

echo "Проверка: может ли ops-manager-1 создать pod?"
kubectl auth can-i create pods --as=ops-manager-1 -n sales || true

echo "Проверка: может ли security-specialist читать secrets?"
kubectl auth can-i get secrets --as=security-specialist -n kube-system || true

echo "Проверка: может ли developer-sales читать secrets в namespace tenant?"
kubectl auth can-i get secrets --as=developer-sales -n tenant || true
