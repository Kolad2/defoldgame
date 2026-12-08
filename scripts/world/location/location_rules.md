# Правила структуры локации

Указаны имена GO из поля `name` компонента `goname` и ID компонентов.

```text
location.go (Location)
├── goname.goname
├── goregistry.script
├── room.model
├── navmesh.navmesh
├── doors.go
│   ├── door_1
│   │   └── door.go (Door)
│   ├── ...
│   └── door_X.go
│       └── door.go (Door)
├── ground.go (Ground)
└── objects (встроенный GO)
    ├── goname.goname (name = objects)
    └── goregistry.script
```
