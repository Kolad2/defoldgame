# Правила структуры локации

Указано поле name из goname и id компонента

```text
location.go (Location)
├── goname.goname
├── room.model
├── navmesh.navmesh
├── doors.go
│   ├── door_1
│   │   └── door.go (Door)
│   ├── ...
│   └── door_X.go
│       └── door.go (Door)
└── ground.go (Ground)
```
