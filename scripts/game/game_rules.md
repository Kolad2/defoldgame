# Правила структуры игры

`game.go` — единственный корневой GO в `game.collection`, ID экземпляра — `game`. Сам файл `game.go` пока без компонентов.

Указаны ID экземпляров и компонентов. Для `world` и `location` указано поле Name из GOName.

```text
game.go (Game)
├── camera
│   └── camera.camera
├── character (Character)
├── npc_1 (Character)
└── world.go (World)
```

Связи родитель — ребёнок заданы в `game.collection`.
`Game.id` берётся из `ids[hash("/game")]`. Мир находится через GORegistry по имени `world`, локация — у мира по имени `location`.
