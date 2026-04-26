# Таблица ролей Kubernetes — PropDevelopment

## Организационная структура и роли

Исходя из структуры команд PropDevelopment (функциональные и операционные команды, DevOps, ИБ, разработчики, инженеры по эксплуатации), определены следующие роли в кластере Kubernetes.

| Роль K8s | Описание | Группа пользователей | Namespace | Разрешённые действия | Запрещённые действия |
|----------|----------|---------------------|-----------|---------------------|---------------------|
| **cluster-admin-role** | Привилегированный администратор кластера | `cluster-admins` (DevOps-инженеры) | Все (`*`) | Все действия со всеми ресурсами, включая просмотр Secrets, управление RBAC, удаление namespace | — |
| **security-admin-role** | Специалист по ИБ — аудит и мониторинг безопасности | `security-admins` (Специалисты ИБ) | Все (`*`) | get, list, watch: Pods, Secrets, ConfigMaps, ServiceAccounts, Roles, RoleBindings, NetworkPolicies, PodSecurityPolicies, Events, Audit Logs | create, update, delete, patch |
| **developer-role** | Разработчик — деплой и управление приложениями | `developers` (Разработчики продуктовых команд) | По домену: `sales`, `tenant`, `finance` | get, list, watch, create, update, patch: Pods, Deployments, Services, ConfigMaps, Ingress; get, list: Secrets (только в своём ns) | delete Secrets, управление RBAC, просмотр других namespace |
| **ops-engineer-role** | Инженер по эксплуатации — мониторинг и диагностика | `ops-engineers` (Инженеры по эксплуатации) | Все (`*`) | get, list, watch: все ресурсы; create: Pods (для отладки); exec в поды | create/delete Deployments, управление RBAC, просмотр Secrets |
| **readonly-role** | Только просмотр — операционные менеджеры | `readonly-users` (Операционные команды / менеджеры) | По домену | get, list, watch: Pods, Services, Deployments, Ingress, ConfigMaps, Events | Любые изменения, просмотр Secrets |
| **namespace-configurator-role** | Настройка кластера в рамках namespace | `configurators` (Ведущие разработчики / архитекторы) | По домену | Все действия с Deployments, Services, ConfigMaps, Ingress, HPA, PodDisruptionBudget; get Secrets | Управление RBAC на уровне кластера, доступ к kube-system |

---

## Namespace-структура по доменам

| Namespace | Домен | Команды, имеющие доступ |
|-----------|-------|------------------------|
| `sales` | Продажи | developers (sales), ops-engineers, readonly-users |
| `tenant` | ЖКУ | developers (tenant), ops-engineers, readonly-users |
| `finance` | Финансы | developers (finance), ops-engineers, readonly-users |
| `data` | Data | developers (data), ops-engineers, readonly-users |
| `smarthome` | Умный дом | developers (smarthome), ops-engineers |
| `kube-system` | Системный | cluster-admins, security-admins (readonly) |
| `monitoring` | Мониторинг | ops-engineers, security-admins |

---

## Матрица прав доступа к ключевым ресурсам

| Ресурс | cluster-admin | security-admin | developer | ops-engineer | readonly | configurator |
|--------|:---:|:---:|:---:|:---:|:---:|:---:|
| Pods | CRUD | R | CRUD (ns) | R + exec | R | CRUD (ns) |
| Secrets | CRUD | R | R (ns) | — | — | — |
| Deployments | CRUD | R | CRUD (ns) | R | R | CRUD (ns) |
| Services | CRUD | R | CRUD (ns) | R | R | CRUD (ns) |
| ConfigMaps | CRUD | R | CRUD (ns) | R | R | CRUD (ns) |
| Roles/RoleBindings | CRUD | R | — | — | — | — |
| ClusterRoles | CRUD | R | — | — | — | — |
| NetworkPolicies | CRUD | R | — | — | — | CRUD (ns) |
| Namespaces | CRUD | R | — | — | — | — |
| Nodes | CRUD | R | — | R | — | — |
| PersistentVolumes | CRUD | R | R | R | — | R |

> R = read (get, list, watch), CRUD = create, read, update, delete, (ns) = только в своём namespace
