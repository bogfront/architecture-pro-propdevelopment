#!/bin/bash
# Скрипт создания пользователей Kubernetes для PropDevelopment
# Использует X.509 сертификаты для аутентификации пользователей через Minikube

set -e

CLUSTER_NAME="minikube"
CERTS_DIR="./certs"
mkdir -p "$CERTS_DIR"

# ─────────────────────────────────────────────────────────────────────────────
# Функция создания пользователя через CSR (Certificate Signing Request)
# ─────────────────────────────────────────────────────────────────────────────
create_user() {
  local USERNAME=$1
  local GROUP=$2

  echo ">>> Создание пользователя: $USERNAME (группа: $GROUP)"

  # 1. Генерация приватного ключа
  openssl genrsa -out "$CERTS_DIR/${USERNAME}.key" 2048 2>/dev/null

  # 2. Создание CSR с указанием группы в поле O (Organization)
  openssl req -new \
    -key "$CERTS_DIR/${USERNAME}.key" \
    -out "$CERTS_DIR/${USERNAME}.csr" \
    -subj "/CN=${USERNAME}/O=${GROUP}" 2>/dev/null

  # 3. Получение CA из Minikube для подписи сертификата
  MINIKUBE_CA_CERT=$(minikube kubectl -- config view --raw -o jsonpath='{.clusters[0].cluster.certificate-authority}' 2>/dev/null || echo "")

  if [ -z "$MINIKUBE_CA_CERT" ]; then
    # Minikube хранит CA по стандартному пути
    CA_CERT="$HOME/.minikube/ca.crt"
    CA_KEY="$HOME/.minikube/ca.key"
  else
    CA_CERT="$MINIKUBE_CA_CERT"
    CA_KEY="${MINIKUBE_CA_CERT%.crt}.key"
  fi

  # 4. Подписываем сертификат (срок действия — 365 дней)
  openssl x509 -req \
    -in "$CERTS_DIR/${USERNAME}.csr" \
    -CA "$CA_CERT" \
    -CAkey "$CA_KEY" \
    -CAcreateserial \
    -out "$CERTS_DIR/${USERNAME}.crt" \
    -days 365 2>/dev/null

  # 5. Добавляем пользователя в kubeconfig
  kubectl config set-credentials "$USERNAME" \
    --client-certificate="$CERTS_DIR/${USERNAME}.crt" \
    --client-key="$CERTS_DIR/${USERNAME}.key"

  # 6. Создаём контекст для пользователя
  kubectl config set-context "${USERNAME}-context" \
    --cluster="$CLUSTER_NAME" \
    --user="$USERNAME"

  echo "    ✓ Пользователь $USERNAME создан"
}

# ─────────────────────────────────────────────────────────────────────────────
# Создание пользователей по ролям PropDevelopment
# ─────────────────────────────────────────────────────────────────────────────

# 1. DevOps-инженер (cluster-admins)
create_user "devops-engineer" "cluster-admins"

# 2. Специалист по ИБ (security-admins)
create_user "security-specialist" "security-admins"

# 3. Разработчик домена Продажи (developers)
create_user "developer-sales" "developers"

# 4. Разработчик домена ЖКУ (developers)
create_user "developer-tenant" "developers"

# 5. Инженер по эксплуатации (ops-engineers)
create_user "ops-engineer-1" "ops-engineers"

# 6. Операционный менеджер — только просмотр (readonly-users)
create_user "ops-manager-1" "readonly-users"

# 7. Ведущий разработчик / конфигуратор (configurators)
create_user "lead-developer" "configurators"

echo ""
echo "=== Все пользователи созданы ==="
echo "Созданные пользователи:"
kubectl config get-users | grep -E "devops-engineer|security-specialist|developer-|ops-engineer-|ops-manager-|lead-developer" || true

echo ""
echo "Для переключения контекста используйте:"
echo "  kubectl config use-context <username>-context"
