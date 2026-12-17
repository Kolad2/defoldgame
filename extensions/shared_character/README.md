# Shared Character

Модульный компонент для Defold 1.14.2. **Source** задаёт один скелет и один
проигрыватель анимации, а **Parts** — независимые отображаемые `.model`.
Тело персонажа, волосы, одежда и обувь подключаются одинаково. Отдельных GO костей
и отдельных анимационных проигрывателей частей нет.

## Ресурс

Рабочий персонаж настроен в `objects/person_female.sharedcharacter`:

```json
{
  "source": "/assets/models/characters/person_female/person_female.model",
  "animation": "Mixamo | Catwalk Walk Forward",
  "parts": [
    {"id": "body", "model": "/assets/models/characters/person_female/person_female.model"},
    {"id": "upper", "model": "/assets/models/clothing/top/top.model"}
  ]
}
```

Source — обычный `.model`, в котором настроены Skeleton и Animations. Из его
rig scene берутся иерархия костей, исходная поза, inverse bind matrices и клипы.
Материалы и геометрия Source сами по себе не отображаются. Чтобы показать тело,
добавьте его модель в Parts, даже если это тот же ресурс, что Source. Defold
разделяет загруженный ресурс; второй проигрыватель для этой записи не создаётся.
Текстуры и геометрия каждой части берутся из её собственного `.model`, её клипы
не проигрываются. Для частей достаточно экспорта без анимационных клипов.

`parts: []` допустим: невидимый компонент продолжает анимацию и позволяет читать
кости через Lua. Количество частей не привязано к слотам одежды. ID уникальны,
содержат латинские буквы, цифры, `_` или `-`. Названия `body` и `upper` — соглашение
этого персонажа, а не обязательные слоты. Поля старого формата `body`/`top` заменены
на `source`/`parts`; рабочий ресурс и шаблон уже переведены на новый формат.

## Редактор

После обновления расширения перезапустите Defold, чтобы загрузить Clojure-плагин
и новый Java builder. Откройте `objects/person_female.sharedcharacter`:

- **Source** выбирает модель со скелетом и анимациями.
- **Animation** задаёт начальный клип; пустое значение оставляет исходную позу.
- **Add Part** добавляет выбранную `.model` с автоматически созданным уникальным ID.
- Части находятся в **Outline**. Выберите часть, чтобы изменить **Id** или **Model**;
  удалите её из Outline, чтобы снять. Доступны обычные undo/redo.
- Предпросмотр показывает только Parts. Source не добавляет скрытую копию тела.

В Text можно редактировать JSON напрямую. Сборщик проверяет структуру, уникальность
ID и ссылки на модели. Проверка скелета выполняется C++ компонентом при загрузке
ресурса и при каждой замене части через Lua; редакторский статический предпросмотр
не является проверкой совместимости.

## Совместимость

Каждая часть проверяется относительно Source, независимо от остальных частей:

1. Наличие скелета и исходной привязки.
2. Наличие всех костей части в Source по ID/имени, включая предков без весов.
3. Совпадение родительских связей.
4. Совпадение inverse bind matrices с абсолютным допуском `0.0001` на элемент;
   значения NaN/Infinity не принимаются.
5. Корректность костной палитры и поддерживаемого формата мешей.

Порядок костей может различаться: используется сопоставление по ID. Скелет части
может быть подмножеством Source, если сохранены её необходимые предки и привязка.
Дополнительные кости, другая иерархия или исходная поза требуют подготовки модели;
автоматического ретаргетинга нет. Некорректная исходная часть не позволяет создать
ресурс компонента. Неудачная динамическая замена сохраняет прежнюю часть и анимацию.

## Lua API и EmmyLua

```lua
local character = msg.url(nil, character_id, "model")
shared_character.play(character, "Mixamo | Catwalk Walk Forward", 0.15, 1)
shared_character.set_playback_rate(character, 0)
shared_character.set_cursor(character, 0.35)

local top = "/assets/models/clothing/top/top.modelc"
local compatible, reason = shared_character.check_part(character, top)
if compatible then
    shared_character.set_part(character, "upper", top)
else
    print(reason)
end

shared_character.set_part(character, "upper", nil) -- снять топ
shared_character.set_part(character, "body", nil)  -- тело снимается так же
shared_character.set_part(character, "body",
    "/assets/models/characters/person_female/person_female.modelc")

local model_space = shared_character.get_bone(character, "hand_r")
local world_space = shared_character.get_bone(character, "hand_r", true)
local stats = shared_character.get_stats(character)
-- rig_instances, bones, part_count, draws, parts, pose_version, cursor
-- stats.parts: таблица { [id_части] = число_вызовов_отрисовки }
```

`set_part(url, id, modelc_or_nil)` добавляет или атомарно заменяет часть. Ошибки
ресурса/совместимости вызывают Lua error, который можно обработать через `pcall`.
Удаление отсутствующей части безопасно. Ни добавление, ни удаление не сбрасывают
анимацию Source. `check_part(url, modelc)` возвращает `true, nil` либо `false, reason`
без изменения компонента. `set_clothing` сохранён как совместимый псевдоним
`set_part`, теперь с произвольным ID.

Старые поля статистики `body_draws`, `clothing_draws`, `clothing_count` сохранены
для совместимости: они выделяют ID `body`, а все остальные части считают одеждой.
Новый код должен использовать `part_count`, `draws`, `parts`.

`play` запускает цикл вперёд с переходом средствами dmRig. `enable`/`disable`
управляют всем компонентом. Поза меняется на очередном обновлении; чтение кости
сразу после `set_cursor` может вернуть предыдущую позу.

Модели из Source и Parts автоматически включаются в архив. Другие модели для
динамической экипировки должны иметь ссылки из включённых ресурсов, например
через factory с прототипом GO и `load_dynamically: true`; создавать этот GO не нужно.
Просто строка пути в Lua не включает модель в сборку.

Аннотации всех функций находятся в `annotations/shared_character.lua` и подключены
через `.emmyrc.json`. Этот файл не нужно подключать через `require`.

## Подготовка и ограничения

В Blender используйте одну арматуру, согласованные трансформации и исходную позу.
Экспортируйте каждую часть с весами и скелетом, без собственных анимаций. Для Defold
оставляйте до четырёх влияний кости на вершину и нормализуйте веса.

- До 128 костей в палитре каждой части; до 256 компонентов на коллекцию.
- Только skinned meshes без morph targets. Симуляция ткани и коррекция пересечений
  с телом не реализованы.
- Общий материал `shared_skin.material` использует albedo `tex0`. PBR,
  произвольные материалы и instancing не реализованы. `preview.material` остаётся
  зависимостью стандартных `.model` для предпросмотра.
- Подготовленный персонаж — 65 костей и четыре меша; топ — один меш без клипов.
  Текстуры лежат в подпапках `textures` соответствующих моделей.
- Используется legacy RenderList API Defold. Собственные bounds/culling
  и полноценный hot reload ресурсов пока не реализованы. После изменения Source,
  Parts, GLB или `.model` перезапускайте игру.
- Изменение Source во время игры не предоставлено: для этого создайте компонент
  с другим ресурсом. Смена Parts доступна во время игры.
- Проверяется Windows x86-64/OpenGL; другим платформам нужна отдельная проверка.

## Сборка

Штатный Model builder импортирует GLB, skeleton, animationset, GPU-буферы и текстуры.
В Defold 1.14.2 несколько мешей могут использовать общие буферы. При отрисовке
каждого меша `SetupPart` учитывает смещения его вершин и индексов.
Наш compiled-ресурс использует protobuf `PrototypeDesc` как контейнер зависимостей:
`source`, `part:<id>`, `material`. Эти записи не создают GO. В рантайме работает один
`dmRig::HRigInstance`; каждый меш получает матрицы из его общей позы.

C++ собирается обычной Build через Extender. Java builder находится в
`plugins/share/shared-character.jar`, исходник — `source/editor`.
Для пересборки JAR используйте CMake с каталогом сборки в `D:/Defold/sandbox`,
настроив `DEFOLD_DIR`, `PLUGIN_JAVA` и `ECJ_JAR`. Рантайм не зависит от Detour;
его локальный кэш ECJ используется только как значение по умолчанию для Java-компилятора.

Временные проверки и их логи находятся в `D:/Defold/sandbox`: `modular-editor-validation.log`,
`modular-project-build.log`, `modular-fixture-build.log`, `modular-runtime.log`.
