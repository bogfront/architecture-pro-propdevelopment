#!/bin/bash
# Скрипт фильтрации Kubernetes Audit Log — PropDevelopment
# Извлекает подозрительные события из audit.log и сохраняет в audit-extract.json

AUDIT_LOG="${1:-/var/log/audit.log}"
OUTPUT_FILE="audit-extract.json"

if [ ! -f "$AUDIT_LOG" ]; then
  echo "WARN: Файл $AUDIT_LOG не найден. Используем тестовые данные."
  # Для демонстрации создаём синтетический audit.log
  AUDIT_LOG="/tmp/audit-demo.log"
  cat <<'DEMOEOF' > "$AUDIT_LOG"
{"kind":"Event","apiVersion":"audit.k8s.io/v1","level":"RequestResponse","auditID":"a1b2c3","stage":"ResponseComplete","requestURI":"/api/v1/namespaces/kube-system/secrets/default-token-xxxxx","verb":"get","user":{"username":"system:serviceaccount:secure-ops:monitoring","groups":["system:serviceaccounts","system:authenticated"]},"sourceIPs":["10.0.0.5"],"objectRef":{"resource":"secrets","namespace":"kube-system","name":"default-token-xxxxx","apiVersion":"v1"},"responseStatus":{"code":200},"requestReceivedTimestamp":"2026-04-26T10:15:00Z","stageTimestamp":"2026-04-26T10:15:00Z"}
{"kind":"Event","apiVersion":"audit.k8s.io/v1","level":"RequestResponse","auditID":"b2c3d4","stage":"ResponseComplete","requestURI":"/api/v1/namespaces/secure-ops/pods","verb":"create","user":{"username":"kubectl-admin","groups":["system:masters"]},"sourceIPs":["192.168.1.10"],"objectRef":{"resource":"pods","namespace":"secure-ops","name":"privileged-pod","apiVersion":"v1"},"requestObject":{"spec":{"containers":[{"name":"pwn","image":"alpine","securityContext":{"privileged":true}}]}},"responseStatus":{"code":201},"requestReceivedTimestamp":"2026-04-26T10:16:30Z","stageTimestamp":"2026-04-26T10:16:30Z"}
{"kind":"Event","apiVersion":"audit.k8s.io/v1","level":"RequestResponse","auditID":"c3d4e5","stage":"ResponseComplete","requestURI":"/api/v1/namespaces/kube-system/pods/coredns-abc123/exec","verb":"create","user":{"username":"kubectl-admin","groups":["system:masters"]},"sourceIPs":["192.168.1.10"],"objectRef":{"resource":"pods","namespace":"kube-system","name":"coredns-abc123","subresource":"exec","apiVersion":"v1"},"responseStatus":{"code":101},"requestReceivedTimestamp":"2026-04-26T10:17:00Z","stageTimestamp":"2026-04-26T10:17:00Z"}
{"kind":"Event","apiVersion":"audit.k8s.io/v1","level":"RequestResponse","auditID":"d4e5f6","stage":"ResponseComplete","requestURI":"/api/v1/namespaces/secure-ops/rolebindings","verb":"create","user":{"username":"kubectl-admin","groups":["system:masters"]},"sourceIPs":["192.168.1.10"],"objectRef":{"resource":"rolebindings","namespace":"secure-ops","name":"escalate-binding","apiVersion":"rbac.authorization.k8s.io/v1"},"requestObject":{"subjects":[{"kind":"ServiceAccount","name":"monitoring","namespace":"secure-ops"}],"roleRef":{"kind":"ClusterRole","name":"cluster-admin"}},"responseStatus":{"code":201},"requestReceivedTimestamp":"2026-04-26T10:18:00Z","stageTimestamp":"2026-04-26T10:18:00Z"}
{"kind":"Event","apiVersion":"audit.k8s.io/v1","level":"Metadata","auditID":"e5f6g7","stage":"ResponseComplete","requestURI":"/api/v1/namespaces/kube-system/configmaps/audit-policy","verb":"delete","user":{"username":"admin","groups":["system:masters"]},"sourceIPs":["192.168.1.10"],"objectRef":{"resource":"configmaps","namespace":"kube-system","name":"audit-policy"},"responseStatus":{"code":200},"requestReceivedTimestamp":"2026-04-26T10:19:00Z","stageTimestamp":"2026-04-26T10:19:00Z"}
{"kind":"Event","apiVersion":"audit.k8s.io/v1","level":"RequestResponse","auditID":"f6g7h8","stage":"ResponseComplete","requestURI":"/api/v1/namespaces/sales/pods","verb":"list","user":{"username":"developer-sales","groups":["developers"]},"sourceIPs":["10.0.0.20"],"objectRef":{"resource":"pods","namespace":"sales"},"responseStatus":{"code":200},"requestReceivedTimestamp":"2026-04-26T10:20:00Z","stageTimestamp":"2026-04-26T10:20:00Z"}
DEMOEOF
  echo "INFO: Создан демо-файл $AUDIT_LOG с синтетическими событиями"
fi

echo "=== Анализ Kubernetes Audit Log ==="
echo "Входной файл: $AUDIT_LOG"
echo "Выходной файл: $OUTPUT_FILE"
echo ""

# Проверяем наличие jq
if ! command -v jq &> /dev/null; then
  echo "ERROR: jq не установлен. Установите: apt-get install jq / brew install jq"
  exit 1
fi

# ─────────────────────────────────────────────────────────────────────────────
# Собираем все подозрительные события
# ─────────────────────────────────────────────────────────────────────────────
echo ">>> Извлечение подозрительных событий..."

TEMP_EVENTS="/tmp/suspicious-events.json"
> "$TEMP_EVENTS"

# 1. Доступ к secrets
echo "  1. Поиск доступа к Secrets..."
jq -c 'select(.objectRef.resource=="secrets" and (.verb=="get" or .verb=="list"))
  | . + {"_suspicionReason": "Несанкционированный доступ к секретам"}' \
  "$AUDIT_LOG" >> "$TEMP_EVENTS" 2>/dev/null || true

# 2. Создание привилегированных подов
echo "  2. Поиск создания привилегированных подов..."
jq -c 'select(
  .objectRef.resource=="pods" and
  .verb=="create" and
  (.requestObject.spec.containers[]?.securityContext.privileged // false) == true
) | . + {"_suspicionReason": "Создание привилегированного пода (privileged: true)"}' \
  "$AUDIT_LOG" >> "$TEMP_EVENTS" 2>/dev/null || true

# 3. kubectl exec в поды (особенно в kube-system)
echo "  3. Поиск kubectl exec..."
jq -c 'select(.verb=="create" and .objectRef.subresource=="exec")
  | . + {"_suspicionReason": "Использование exec в под — потенциальное несанкционированное выполнение команд"}' \
  "$AUDIT_LOG" >> "$TEMP_EVENTS" 2>/dev/null || true

# 4. Создание RoleBinding с привилегированными правами
echo "  4. Поиск опасных RoleBinding..."
jq -c 'select(
  .objectRef.resource=="rolebindings" and
  .verb=="create" and
  (.requestObject.roleRef.name // "" | test("cluster-admin|admin"; "i"))
) | . + {"_suspicionReason": "Создание RoleBinding с правами cluster-admin — потенциальная эскалация привилегий"}' \
  "$AUDIT_LOG" >> "$TEMP_EVENTS" 2>/dev/null || true

# 5. Удаление audit-policy (попытка скрыть следы)
echo "  5. Поиск изменений audit-policy..."
grep -i 'audit-policy\|audit_policy' "$AUDIT_LOG" | \
  while IFS= read -r line; do
    echo "$line" | jq -c '. + {"_suspicionReason": "Удаление или изменение политики аудита — попытка скрыть следы"}' 2>/dev/null || true
  done >> "$TEMP_EVENTS" || true

# 6. Доступ к ресурсам kube-system от ServiceAccount из других namespace
echo "  6. Поиск кросс-namespace доступа к kube-system..."
jq -c 'select(
  .objectRef.namespace=="kube-system" and
  (.user.username | test("serviceaccount")) and
  (.user.username | test("kube-system") | not)
) | . + {"_suspicionReason": "ServiceAccount из другого namespace обращается к kube-system"}' \
  "$AUDIT_LOG" >> "$TEMP_EVENTS" 2>/dev/null || true

# 7. Удаление объектов в kube-system
echo "  7. Поиск удалений в kube-system..."
jq -c 'select(.objectRef.namespace=="kube-system" and .verb=="delete")
  | . + {"_suspicionReason": "Удаление ресурса в системном namespace kube-system"}' \
  "$AUDIT_LOG" >> "$TEMP_EVENTS" 2>/dev/null || true

# ─────────────────────────────────────────────────────────────────────────────
# Формируем итоговый JSON
# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo ">>> Формирование $OUTPUT_FILE..."

{
  echo "["
  # Убираем дубликаты по auditID и оборачиваем в массив
  sort -u "$TEMP_EVENTS" | \
    jq -s 'group_by(.auditID) | map(.[0]) | sort_by(.requestReceivedTimestamp)' 2>/dev/null | \
    python3 -c "
import sys, json
data = json.load(sys.stdin)
for i, item in enumerate(data):
    comma = ',' if i < len(data)-1 else ''
    print(json.dumps(item, ensure_ascii=False, indent=2) + comma)
" 2>/dev/null || cat "$TEMP_EVENTS"
  echo "]"
} > "$OUTPUT_FILE" 2>/dev/null || {
  # Fallback: просто собираем events
  echo "[" > "$OUTPUT_FILE"
  cat "$TEMP_EVENTS" | sed '$!s/$/,/' >> "$OUTPUT_FILE"
  echo "]" >> "$OUTPUT_FILE"
}

# Подсчёт найденных событий
EVENT_COUNT=$(grep -c '"auditID"' "$OUTPUT_FILE" 2>/dev/null || echo "N/A")
echo ""
echo "=== Результат ==="
echo "Найдено подозрительных событий: $EVENT_COUNT"
echo "Сохранено в: $OUTPUT_FILE"
echo ""
echo "=== Краткая сводка по типам событий ==="
echo "Доступ к secrets:"
jq '[.[] | select(.objectRef.resource=="secrets")] | length' "$OUTPUT_FILE" 2>/dev/null || echo "0"
echo "Привилегированные поды:"
jq '[.[] | select(.objectRef.resource=="pods" and .verb=="create")] | length' "$OUTPUT_FILE" 2>/dev/null || echo "0"
echo "kubectl exec:"
jq '[.[] | select(.objectRef.subresource=="exec")] | length' "$OUTPUT_FILE" 2>/dev/null || echo "0"
echo "Опасные RoleBinding:"
jq '[.[] | select(.objectRef.resource=="rolebindings")] | length' "$OUTPUT_FILE" 2>/dev/null || echo "0"
echo "Удаления в kube-system:"
jq '[.[] | select(.objectRef.namespace=="kube-system" and .verb=="delete")] | length' "$OUTPUT_FILE" 2>/dev/null || echo "0"

rm -f "$TEMP_EVENTS"
