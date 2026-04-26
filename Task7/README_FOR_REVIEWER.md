# Task 7 — Аудит и обеспечение соответствия политике безопасности контейнеров

## Структура файлов

```
Task7/
├── 01-create-namespace.yaml          # Namespace audit-zone с PodSecurity restricted
├── insecure-manifests/
│   ├── 01-privileged-pod.yaml        # Нарушение: privileged: true
│   ├── 02-hostpath-pod.yaml          # Нарушение: hostPath volume
│   └── 03-root-user-pod.yaml         # Нарушение: runAsUser: 0 (root)
├── secure-manifests/
│   ├── 01-secure.yaml                # Исправление 01: убран privileged, добавлен non-root
│   ├── 02-secure.yaml                # Исправление 02: hostPath → emptyDir
│   └── 03-secure.yaml                # Исправление 03: root → UID 1000
├── gatekeeper/
│   ├── constraint-templates/
│   │   ├── privileged.yaml           # ConstraintTemplate: запрет privileged
│   │   ├── hostpath.yaml             # ConstraintTemplate: запрет hostPath
│   │   └── runasnonroot.yaml         # ConstraintTemplate: требование non-root + readOnly
│   └── constraints/
│       ├── privileged.yaml           # Constraint: применяет запрет privileged
│       ├── hostpath.yaml             # Constraint: применяет запрет hostPath
│       └── runasnonroot.yaml         # Constraint: применяет требование non-root
├── verify/
│   ├── verify-admission.sh           # Установка и проверка всей цепочки
│   └── validate-security.sh          # Аудит текущего состояния безопасности
├── audit-policy.yaml                 # Политика аудита Kubernetes
└── README_FOR_REVIEWER.md            # Этот файл
```

## Как воспроизвести

### Предварительные требования
- Minikube v1.30+
- kubectl
- Kubernetes 1.25+ (для PodSecurity Admission)

### Шаг 1: Запуск Minikube с аудитом

```bash
# Сохраняем audit-policy.yaml в нужное место
mkdir -p ~/.minikube/files/etc/ssl/certs
cp audit-policy.yaml ~/.minikube/files/etc/kubernetes/

minikube start \
  --extra-config=apiserver.audit-policy-file=/etc/kubernetes/audit-policy.yaml \
  --extra-config=apiserver.audit-log-path=/var/log/audit.log
```

### Шаг 2: Создание namespace с PodSecurity

```bash
kubectl apply -f 01-create-namespace.yaml
```

### Шаг 3: Установка OPA Gatekeeper и применение политик

```bash
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/release-3.14/deploy/gatekeeper.yaml
kubectl wait --for=condition=Ready pod -l control-plane=controller-manager -n gatekeeper-system --timeout=120s

kubectl apply -f gatekeeper/constraint-templates/
sleep 15  # Ожидание синхронизации CRD
kubectl apply -f gatekeeper/constraints/
```

### Шаг 4: Проверка блокировки небезопасных подов

```bash
# Все три команды должны вернуть ошибку (admission controller блокирует)
kubectl apply -f insecure-manifests/01-privileged-pod.yaml  # BLOCKED
kubectl apply -f insecure-manifests/02-hostpath-pod.yaml    # BLOCKED
kubectl apply -f insecure-manifests/03-root-user-pod.yaml   # BLOCKED
```

### Шаг 5: Применение безопасных манифестов

```bash
# Все три команды должны выполниться успешно
kubectl apply -f secure-manifests/01-secure.yaml  # ALLOWED
kubectl apply -f secure-manifests/02-secure.yaml  # ALLOWED
kubectl apply -f secure-manifests/03-secure.yaml  # ALLOWED
```

### Шаг 6: Автоматическая проверка

```bash
cd verify/
bash verify-admission.sh    # Полный тест цепочки
bash validate-security.sh   # Аудит текущего состояния
```

## Применённые механизмы безопасности

### PodSecurity Admission (встроенный в Kubernetes 1.25+)
- Уровень `restricted` в namespace `audit-zone`
- Блокирует: privileged, hostPath, root UID, отсутствие readOnlyRootFilesystem

### OPA Gatekeeper (дополнительный уровень)
- `K8sNoPrivilegedContainers` — явный запрет `privileged: true`
- `K8sNoHostPath` — явный запрет `hostPath` volumes
- `K8sRunAsNonRoot` — требование `runAsNonRoot`, `readOnlyRootFilesystem`, запрет `allowPrivilegeEscalation`

### Исправления в безопасных манифестах
| Нарушение | Исправление |
|-----------|-------------|
| `privileged: true` | Убрано, добавлен `allowPrivilegeEscalation: false` |
| `hostPath` | Заменён на `emptyDir` |
| `runAsUser: 0` | Заменён на `runAsUser: 1000`, добавлен `runAsNonRoot: true` |
| Отсутствие `readOnlyRootFilesystem` | Добавлено `readOnlyRootFilesystem: true` + emptyDir для записи |
| Отсутствие `capabilities.drop` | Добавлено `capabilities.drop: [ALL]` |
| Отсутствие `seccompProfile` | Добавлен `seccompProfile.type: RuntimeDefault` |
