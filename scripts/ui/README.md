# Кнопка с повторением текстуры

`button.gui` — размер и расположение. У `button` и `center` меняйте **Size**,
оставляя **Scale = 1** и **Slice 9 = 0**. Разделение на девять областей делает
`tiled_frame.fp`, подключённый через `tiled_frame.material`.

Поведение соответствует `Frame(tile=True)` в Ren'Py: углы сохраняют размер,
прямые края и центр повторяются; последний повтор обрезается. Масштаб рисунка
не зависит от ширины и высоты узла. Это не режим `tile="integer"`.

Настройки рисунка в редакторе `tiled_frame.material`, раздел **Fragment Constants**:

- `frame_borders` — границы в исходной картинке: X слева, Y сверху, Z справа, W снизу.
- `frame_density.x` — постоянный масштаб рисунка. Сейчас 0.5: 48 пикселей
  исходника занимают 24 единицы GUI и при расширении кнопки, и при наведении.
- `frame_size.z/w` — ширина/высота исходных изображений, сейчас 256×256.
- `frame_size.x/y` — размер для предпросмотра; при запуске берётся из **Size** узла.

Например, уменьшите `frame_density.x` до 0.35, чтобы сделать углы и узор мельче,
сохранив размер кнопки.

- `hover_scale.x` — доля ширины центра при наведении: 0.94 = 94% (уменьшение на 6%).
- `hover_scale.y` — доля высоты центра при наведении: 0.94 = 94% (уменьшение на 6%).
  Например, X = 0.98 и Y = 0.90 уменьшают ширину на 2%, высоту на 10%.
  Значение 1 отключает уменьшение по соответствующей оси. Допустимый диапазон 0..1;
  минимальный размер по границам рамки имеет приоритет. Z/W не используются.
  У `frame_density` используется только X; Y/Z/W свободны.
После изменения материала сохраните его и перезапустите игру.

В начале `button.gui_script` остаётся `HOVER_TIME` — время перехода при наведении.

При наведении анимируется **Size**, а не Scale: края центра не сжимаются.
Размер ограничен суммой противоположных границ плюс одной единицей GUI,
чтобы углы не перекрывались. Надпись и внешняя рамка неподвижны.

Скрипт читает границы, масштаб и размер исходника из материала каждого узла.
Он обновляет только X/Y у `frame_size`, сохраняя Z/W, и вычисляет минимальный
размер из настроек материала. Границы и масштаб скрипт не перезаписывает.

Рамка и центр подключены отдельными однокадровыми `.tilesource` без обрезки,
отступов и экструзии. Их изображения 256×256 занимают всю текстуру и дают UV 0..1;
обычный упакованный атлас материалу `tiled_frame` напрямую не подходит.
При замене этих изображений размер плитки должен совпадать с размером всей
картинки, а текстура не должна получать дополнительные пустые поля.
Материал тени отдельно учитывает поля своей маски через `mask_uv`.

Имена исходных файлов обратны их содержимому: `button_center.png` — золотая
рамка, `button_edges.png` — тёмная вставка. Исходные PNG не изменены.
Повторение не исправляет швы исходной текстуры: для невидимых стыков узор
в повторяемых областях должен быть бесшовным.

## Внутренняя тень на SDF

`assets/ui/button/button_inner_mask.png` — исходная непрозрачная маска с усиленными
углами: белое внутри рамки, чёрное снаружи. Она сохранена для редактирования.
В игре используется `assets/ui/button/button_inner_sdf.png`, вычисленная из неё
точным евклидовым преобразованием расстояний, без повторной генерации контура.

SDF хранит расстояние до края: положительное внутри отверстия, отрицательное
снаружи. Шейдер строит переход через smoothstep и сглаживает сам контур через
производные экрана. Сетка размытия 5×5 и расширение по четырём направлениям удалены.
Теперь нужно 8 выборок текстуры вместо прежних 126 при положительной ширине тени.

Четыре части SDF привязаны к соответствующим углам рамки; расстояния объединяются
операцией min. Поле не повторяется вдоль сторон: это предотвращает повторение
угловых теней при расширении кнопки. Масштаб исходного контура задаётся
`frame_density.x`, а размер исходной системы координат — `frame_size.z/w` (256×256).
Параметры разреза `mask_borders` и `frame_borders` материалу тени больше не нужны.

Узел `inner_shadow` рисуется между `center` и `frame`; надпись находится выше.
Тень привязана к неподвижной рамке. Проявление, ширина внутрь, смещение и мягкость
следуют тому же переходу, что и уменьшение центра. При быстром повторном наведении
переход продолжается с текущего состояния. В покое узел отключён.

Настройки **Fragment Constants** у `inner_shadow.material`:

- `shadow_color` — RGB цвет тени; W — максимальная непрозрачность (0..1).
- `shadow_offset` — X смещение вправо, Y вниз, в единицах GUI. (0, 0) даёт
  тень по всему контуру; например (5, 4) смещает её к верхнему и левому краю.
- `shadow_spread.x` — ширина тени внутрь, в единицах GUI, не меньше 0.
- `shadow_softness.x` — полуширина плавного перехода по расстоянию, в единицах GUI.
  При 0 остаётся только сглаживание края на уровне экранного пикселя.
- `shadow_progress.x` — 0..1 для предпросмотра; в игре управляется анимацией.
  Значение 1 позволяет увидеть тень в GUI-редакторе.

`frame_size` и `frame_density` в материале тени — начальные значения предпросмотра;
в игре они синхронизируются с внешней рамкой. `mask_uv` — служебные координаты SDF
в дополненной текстуре Defold; они вычисляются при запуске.

### Формат и пересчёт SDF

Размер PNG 1254×1254. Данные закодированы с точностью 16 бит в двух 8-битных
каналах: R — старший байт, G — младший, A = 255. B дублирует старший байт и
не участвует в расчёте. Цветной вид этой PNG является кодировкой данных.
Декодирование: `(dot(RG, (256, 1)) / 257 * 2 - 1) * sdf_range.x`.
Линейная фильтрация совместима с этой кодировкой.

`sdf_range.x = 64` — диапазон расстояний в единицах исходника 256×256.
Это параметр кодирования, а не настройка силы тени: менять его отдельно от
пересчёта PNG нельзя. При масштабе 0.5 диапазон составляет ±32 единицы GUI;
ширину и мягкость тени следует выбирать в пределах этого диапазона.
Для текстуры нужны RGB/RGBA без сжатия с потерями и без изменения цветовых каналов;
стандартный профиль Defold RGBA подходит.

Пересчёт после изменения исходной маски:

```powershell
& 'D:\Defold\sandbox\build_button_sdf.ps1'
```

Скрипт проверяет преобразование расстояний на небольшом эталоне полным перебором,
точность кодирования и сохранение знака расстояния для каждого пикселя маски.
Он находится в sandbox согласно правилам проекта. После пересчёта соберите игру заново.

### Запрос генерации маски

Последняя правка выполнена встроенным image_gen по предыдущей маске:

> Edit target: the attached opaque black-and-white 1254x1254 UI inner-shadow mask. Change ONLY the four curved corner cutouts. Make the black corner lobes fuller and more pronounced, intruding about 25-35 pixels farther diagonally into the white opening at each corner (about 25% stronger corner curvature). Keep the long straight white/black boundaries at exactly x=93, x=1160, y=93, y=1160 and preserve the locations where the corner curves join those straight edges, around coordinate 230 from each near edge. The edits must stay inside the four 235x235 corner squares; do NOT extend any corner feature into the repeating straight sections. Use smoothly rounded, fuller slightly squarish corner lobes, not sharp spikes, circles floating separately, or chamfers. Match all four corners symmetrically. Keep the same 1254x1254 canvas, same framing and alignment, no resizing, no border-width changes, no added margin. Pure solid white aperture and solid opaque black exterior, crisp lightly antialiased edge. No texture, gradients, blur, shadows, text, or transparency. This is a technical mask for the existing button, not a new decorative design.

Результат потребовал угловых областей немного больше запрошенных;
разбиение маски настроено под фактический контур через `mask_borders`.

Исходная генерация:

Built-in image_gen, исходник: `assets/ui/button/button_center.png`.

> Use case: precise-object-edit. Create a technical opaque grayscale mask for the attached 256x256 game UI frame. Preserve EXACT canvas registration and inner aperture silhouette: no cropping, margins, rotation or redesign. Output a square PNG ideally 256x256. White (#FFFFFF) only inside the large central opening. Black (#000000) everywhere occupied by the golden frame AND outside the outer frame. No transparency: opaque RGB black and white mask. Follow the smooth clean inner boundary of the frame: straight boundaries near x=18 and x=238 and y=18 and y=238 in source coordinates, with the inward curved cutouts surrounding the four corner gold rivets (transition to horizontal top/bottom around x=47 and x=209; vertical sides around y=47 and y=209). Remove the tiny incidental ragged gold/red flecks along the bottom/right interior; keep smooth clean intended contour. No gold, no gray fill, no rivets drawn, no texture, no shadows, no blur, no lettering. Only one solid white central opening with crisp lightly antialiased boundary on solid black. The mask must align with the original frame when superimposed at identical canvas size.

