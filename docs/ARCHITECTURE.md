# Arquitectura — Simulador de Ecosistema Autónomo

Motor de simulación en Godot 4. Objetivo: descubrir el punto exacto donde una cadena de automatización deja de ser autosuficiente.

## Principio rector

El mundo no conoce cadenas productivas completas. Solo reglas locales:

- **Necesidad** → genera una orden
- **Capacidad** → un agente puede reclamarla
- **Receta / proveedor** → si falta un input, nace una orden hija

Las cadenas largas emergen de dependencias, no de scripts manuales.

## Capas

```
PRESENTACIÓN   Grid2D + DebugPanel (solo observan)
SIMULACIÓN     SimulationClock → Systems (orden fijo por tick)
DOMINIO        Entities + Components + Orders + Recipes + Events
DATOS          Resources (.tres): ítems, recetas, plantillas, piezas
```

La presentación nunca escribe lógica de negocio.

## Decisiones cerradas (fase 0)

| Tema | Decisión |
|------|----------|
| Entity | `RefCounted` pura + renderer delgado (no un Node por entidad) |
| Tick | 10 Hz lógico, `time_scale` configurable |
| RNG | Semilla fija desde el registry (replays de colapso) |
| Inventario | Solo local; “inventario global” es métrica agregada |
| Tipos de entidad | Plantillas de datos (`.tres`), no herencia profunda |
| Piezas de robot | Datos tipados dentro de `PartsComponent` |

## Entity–Component–System híbrido

- **Entity**: id estable, tipo, posición en grid, status, diccionario de componentes
- **Component**: datos + API mínima; emite eventos / solicita órdenes; no conoce UI ni robots concretos
- **System**: lógica global que itera por interés en un orden fijo de tick

### Status de entidad / objeto

`OPERATIONAL` → `WORN` → `BROKEN` → `OFFLINE`

La falla no destruye: cambia estado y dispara necesidades.

### Componentes previstos

| Componente | Rol |
|------------|-----|
| HealthComponent | Integridad / operativo |
| EnergyComponent | Batería, umbrales de recarga |
| InventoryComponent | Slots, stacks, reservas |
| WearComponent | Desgaste y probabilidad de falla |
| PartsComponent | Cuerpo (6 partes) + módulos de torso |
| ProductionComponent | Cola de craft, tiempo, energía |
| RepairComponent | Capacidad de reparar |
| TaskComponent | Trabajo actual y progreso |
| NavigationComponent | Path en grid |
| AIComponent | FSM / scoring de órdenes |
| PowerSourceComponent | Generación (paneles) |

## Órdenes (Job Board)

Tipos: `REPAIR`, `BUILD`, `TRANSPORT`, `MINE`, `HARVEST`, `CRAFT`, `RECHARGE`, `INSPECT`

Campos clave: `priority`, `status`, `payload`, `requester_id`, `claimed_by_id`, `blocked_reason`, `parent_order_id`.

Estados: `PENDING` → `CLAIMED` → `IN_PROGRESS` → (`BLOCKED` | `DONE` | `FAILED` | `CANCELLED`).

Las órdenes bloqueadas por faltantes crean órdenes hijas; la trazabilidad vía `parent_order_id` responde “¿qué falló primero?”.

## Recetas y proveedores

`Recipe` + `ItemProviderRegistry` en datos. Añadir un material = ítem + receta + tag de facility, sin tocar la IA.

## Event Bus

Pub/sub tipado por nombre (`entity_broken`, `order_created`, `order_blocked`, `resource_depleted`, …). Desacopla componentes de consumidores (órdenes, métricas, UI).

## Orden de systems por tick

1. WearSystem  
2. EnergySystem  
3. NeedsSystem  
4. ProductionSystem  
5. OrderSystem  
6. AISystem  
7. NavigationSystem  
8. TaskExecutionSystem  
9. MetricsSystem  

## IA inicial

FSM: `IDLE` → `CLAIM_ORDER` → `MOVE_TO` → `EXECUTE` → (`BLOCKED` | `RECHARGE` | `DONE`) → `IDLE`

Score de claim: prioridad − distancia − penalización de energía + bonus de rol.

Sin machine learning.

## Recursos iniciales

Hierro, Acero, Componentes electrónicos, Motores, Baterías, Verduras, Agua.

Cadena ejemplo (emergente): Hierro → Fundición → Acero → Fábrica de piezas → Brazo → Robot reparado.

## Métricas / debug

Conteo de robots, órdenes por estado, energía neta, producción, dañados, inventario agregado, tiempo medio de reparación, cuellos de botella. `CollapseReport` cuando umbrales se cruzan.

## Hoja de ruta

| Fase | Entregable |
|------|------------|
| 0 | Arquitectura (este documento) — hecha |
| 1 | Carpetas + `project.godot` — hecha |
| 2 | Entidades + registry — hecha |
| 3 | Componentes base — hecha |
| 4 | Órdenes + EventBus — hecha |
| 5 | Robots + AI FSM — hecha |
| 6 | Producción + recetas — hecha |
| 7 | Desgaste — hecha |
| 8 | Energía + paneles — hecha |
| 9 | Reparación real — hecha |
| 10 | Logística — hecha |
| 11 | Grid 2D + debug panel — hecha |
| 12 | Estrés / colapso — hecha |
| 4 | Órdenes + EventBus |
| 5 | Robots + AI FSM |
| 6 | Producción + recetas |
| 7 | Desgaste |
| 8 | Energía + paneles |
| 9 | Reparación real |
| 10 | Logística |
| 11 | Grid 2D + debug panel |
| 12 | Estrés / colapso |

## Mejoras futuras (no implementar aún)

- `SimulationCore` headless sin nodos Godot (tests / benchmarks)
- Índices espaciales (grid hash) y pools de órdenes
- Soft-claim con timeout
- Reservations de inventario (`reserve` / `commit` / `release`)
- Pathfinding cada N ticks bajo carga
- Promover piezas críticas a entidades cuando haga falta scrap fino
