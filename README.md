# Cron Orchestrator

**Distributed Serverless Scheduler / Cloud Cron Replacement**

Cron Orchestrator es un orquestador de tareas programadas tipo `cron`
distribuido, sin servidores, construido sobre arquitectura serverless.

Permite definir tareas programadas (backups, sincronizaciones,
integraciones, importaciones, etc.) y ejecutarlas de forma confiable
con: - retries automáticos - ejecución desacoplada - trazabilidad -
alertas - multi-tenant

El objetivo del proyecto es reemplazar el modelo tradicional:

    servidor + scripts + crontab

por:

    API → Scheduler → Orchestrator → Workers → Resultados + Alertas

------------------------------------------------------------------------

## Problema que resuelve

Las empresas todavía dependen de servidores con cron:

-   backups nocturnos
-   sincronización con ERP
-   importaciones de datos
-   scripts batch

Cuando fallan: - nadie se entera - no hay logs centralizados - no hay
retry - no hay auditoría

Este sistema convierte esas tareas en **jobs confiables en la nube**.

------------------------------------------------------------------------

## Arquitectura

                  +------------------+
                  |        API       |
                  |    POST /tasks   |
                  +---------+--------+
                            |
                            v
                    +--------------+
                    |   DynamoDB   |
                    | task storage |
                    +------+-------+
                           |
                           v
                   +----------------+
                   | EventBridge    |  (cron/rate)
                   | Scheduler      |
                   +-------+--------+
                           |
                           v
                  +-------------------+
                  | start_execution   |
                  | (Lambda)          |
                  +---------+---------+
                            |
                            v
                    +---------------+
                    | StepFunctions |
                    | Orchestrator  |
                    +-------+-------+
                            |
             +--------------+--------------+
             |                             |
             v                             v
     +---------------+           +------------------+
     | get_task      |           | notify_failure   |
     | read Dynamo   |           | alerts/logging   |
     +-------+-------+           +------------------+
             |
             v
     +---------------+
     | run_task      |
     | dispatcher    |
     +-------+-------+
             |
             v
     +------------------------+
     | Worker Lambda/Container|
     +------------------------+

------------------------------------------------------------------------

## Componentes

  Componente        Función
  ----------------- ------------------------
  DynamoDB          Persistencia de tareas
  EventBridge       Scheduler cron
  StepFunctions     Orquestación y retries
  get_task          Lee la definición real
  run_task          Ejecuta el destino
  start_execution   Inicia el workflow
  notify_failure    Maneja fallos
  API Gateway       Interfaz HTTP

------------------------------------------------------------------------

## Modelo de datos

Tabla: `scheduled_tasks`

Claves:

    PK = TENANT#<tenantId>
    SK = TASK#<taskId>

Ejemplo:

``` json
{
  "PK": "TENANT#tenant1",
  "SK": "TASK#demo-task",
  "tenantId": "tenant1",
  "taskId": "demo-task",
  "enabled": true,
  "schedule": "rate(1 minute)",
  "target": { "type": "lambda", "lambdaName": "cron-orchestrator-local-worker-echo" },
  "input": { "hello": "REAL_AFTER_RESTART" }
}
```

------------------------------------------------------------------------

## Endpoints

### Crear tarea

`POST /tasks`

``` json
{
  "tenantId": "tenant1",
  "taskId": "demo-task",
  "enabled": true,
  "schedule": "rate(1 minute)",
  "target": {
    "type": "lambda",
    "lambdaName": "cron-orchestrator-local-worker-echo"
  },
  "input": {
    "hello": "REAL_AFTER_RESTART"
  }
}
```

### Obtener tarea

`GET /tasks/{tenantId}/{taskId}`

### Listar tareas

`GET /tasks?tenantId=tenant1`

### Deshabilitar tarea

`PATCH /tasks/{tenantId}/{taskId}`

``` json
{ "enabled": false }
```

### Eliminar tarea

`DELETE /tasks/{tenantId}/{taskId}`

------------------------------------------------------------------------

## Levantar el proyecto en local

Requisitos: - Docker - LocalStack - Terraform - Go

### 1. Inicializar Go

    make go-init

### 2. Compilar Lambdas

    make build

### 3. Desplegar infraestructura

    cd infra/terraform/envs/local
    terraform apply -auto-approve

------------------------------------------------------------------------

## Crear una tarea de prueba

Primero obtén la tabla:

    TABLE=$(terraform output -raw table_name)

Insertar tarea:

    awslocal dynamodb put-item \
      --table-name "$TABLE" \
      --item '{
        "PK": {"S":"TENANT#tenant1"},
        "SK": {"S":"TASK#demo-task"},
        "tenantId": {"S":"tenant1"},
        "taskId": {"S":"demo-task"},
        "enabled": {"BOOL": true},
        "target": {"M": {"type":{"S":"lambda"}, "lambdaName":{"S":"cron-orchestrator-local-worker-echo"}}},
        "input": {"M": {"hello":{"S":"REAL_AFTER_RESTART"}}}
      }'

------------------------------------------------------------------------

## Ejecutar manualmente

    SFN_ARN=$(awslocal stepfunctions list-state-machines --query 'stateMachines[0].stateMachineArn' --output text)

    awslocal stepfunctions start-execution \
      --state-machine-arn "$SFN_ARN" \
      --input '{"tenantId":"tenant1","taskId":"demo-task"}'

------------------------------------------------------------------------

## Ver resultado

    EXEC_ARN=$(awslocal stepfunctions list-executions --state-machine-arn "$SFN_ARN" --query 'executions[0].executionArn' --output text)

    awslocal stepfunctions get-execution-history --execution-arn "$EXEC_ARN"

Salida esperada:

``` json
{
  "ok": true,
  "result": {
    "hello": "REAL_AFTER_RESTART",
    "worker": "echo"
  },
  "target": "cron-orchestrator-local-worker-echo",
  "taskId": "demo-task",
  "tenantId": "tenant1"
}
```

------------------------------------------------------------------------

## Cron automático

El scheduler ejecuta la tarea cada minuto automáticamente.

Puedes verificar nuevas ejecuciones:

    awslocal stepfunctions list-executions --state-machine-arn "$SFN_ARN"

------------------------------------------------------------------------

## Qué demuestra esta POC

-   Scheduler distribuido
-   Orquestación de workflows
-   Retry automático
-   Ejecución desacoplada
-   Multi-tenant ready
-   Sin servidores

Es un reemplazo real de `cron`.

------------------------------------------------------------------------

## Roadmap

-   Historial de ejecuciones
-   Alertas por email/Slack
-   Webhooks HTTP
-   Ejecución en contenedores (Fargate)
-   UI Web
-   Autenticación multi-tenant

------------------------------------------------------------------------

## Licencia

MIT
