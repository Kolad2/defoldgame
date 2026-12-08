# Правила структуры стула

Группа коллизии `interaction_area` — `interaction`, чтобы область находилась через `Area:find_first()`.

Область статическая: она служит для выбора стула и не должна падать под действием гравитации.

Клик по области задаёт `OrderSitting:create(chair)` через `Brain:set_order()`, заменяя текущий приказ и очищая очередь. При активации приказа персонаж останавливается, сразу перемещается на стул и проигрывает `SITTING_IDLE`.

Текущий `OrderSitting` служит маркером состояния сидения; отдельного свойства `sitting` у персонажа нет. Приказ остаётся текущим до замены или явного завершения. Следующий приказ движения возвращает персонажа к ходьбе.

`Chair:get_sitting_transform()` учитывает положение и поворот стула. Локальная точка `(0, 0, -0.047717974)` — проекция узла `seat` из текущего GLB на пол. Высоту таза задаёт анимация `SITTING_IDLE`; прибавлять к позиции GO высоту сиденья не нужно.

```text
chair.go (Chair)
├── chair.model
├── goname.goname
├── gotype.gotype (type = Chair)
├── goregistry.script
└── interaction_area.go (Area)
    ├── goname.goname
    ├── goregistry.script
    └── collisionobject.collisionobject
```
