# Clarity UI — Luau / executor

Версия 1.4.3: кнопки снова тёмные и сохраняют компактную ширину при растягивании; toggle выровнен по строке, а стандартная ширина полей и слайдера равна 136 px. Версия 1.4.2: цвет фона, секций, полей и слайдера заменён на нейтральный тёмно-серый без фиолетового оттенка. Версия 1.4.1: исправлена ошибка, из-за которой градиент умножался на тёмный фон и создавал чёрные блоки. Версия 1.4.0: исправлен скачок окна при растягивании и выровнено перетаскивание. Слабый градиент добавлен к окну, секциям, слайдеру; toggle получил тень, dropdown выровнен. Ранее, версия 1.3.0: очень слабый вертикальный градиент фона меню. Текст минимум 12 px, синхронизированная чёрная тень со смещением (1, 1), плоское окно без двойного контура, исправленное перетаскивание и resize за нижний правый угол. Колонки, поля и расположение биндов пересчитываются при изменении размера. Бинд и colorbox могут находиться в одной строке. Исходный API сохранён.

Библиотека интерфейса по четырём предоставленным скриншотам: тёмное окно 480×540, две колонки, маленькие квадратные переключатели, тонкие слайдеры, вкладки, выпадающие списки, HSV-палитра с прозрачностью, бинды и конфиги. Названия из игрового меню сохранены в демонстрации; элементы меняют только состояние UI и вызывают callbacks.

## Быстрый запуск

Из репозитория `tanchdenis/clarit` запусти в executor:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/tanchdenis/clarit/main/Standalone.lua"))()
```

`Example.lua` в репозитории также загружает `Library.lua` по этому адресу.

1. Для запуска одним скриптом открой `Standalone.lua` и вставь весь текст в executor.
2. Для использования библиотеки распакуй папку `clarity-ui` в папку `workspace` своего executor. Запусти содержимое `Example.lua` или:

```lua
loadstring(readfile("clarity-ui/Example.lua"))()
```

`Insert` скрывает и показывает окно. Перетаскивание — за заголовок; изменение размера — за невидимую область в нижнем правом углу. ЛКМ по `[none]` начинает назначение бинда; следующая клавиша или кнопка мыши назначает его. `Escape` отменяет назначение или закрывает popup, `Backspace`/`Delete` очищает бинд. ПКМ по бинду открывает `on hotkey` (удержание), `toggle`, `always on`. Нажатие на colorbox открывает палитру. Нижняя полоса задаёт непрозрачность поверх шахматного фона: 0 — прозрачный, 1 — непрозрачный.

Пример конфигов находится во вкладке `misc`. Файлы сохраняются в `clarity-ui/configs/`. Имя допускает латинские буквы, цифры, `_` и `-`.

## Использование в своём скрипте

```lua
local UI = loadstring(readfile("clarity-ui/Library.lua"))()
local assets = UI.LoadAssets()
local window = UI:CreateWindow({ Title = "clarity", Assets = assets })
local tab = window:Tab("main")
local section = tab:Section({ Name = "settings", Side = "left", Height = 490 })

local enabled = section:Toggle({
    Name = "enabled", Flag = "enabled", Default = false,
    Callback = function(value) print(value) end,
})
enabled:Keybind({ Flag = "enabled_key", Key = "E", Mode = "toggle",
    OnActive = function(active) enabled:Set(active) end,
})
section:Slider({ Name = "amount", Flag = "amount", Min = 0, Max = 100,
    Step = 1, Default = 25, Suffix = "%", Callback = print })
section:Dropdown({ Name = "style", Flag = "style", Items = { "default", "corners" } })
section:Dropdown({ Name = "parts", Flag = "parts", Multi = true,
    Items = { "head", "body" }, Default = {} })
section:Colorpicker({ Name = "color", Flag = "color", Default = Color3.fromRGB(0, 211, 159),
    Callback = function(value) print(value.Color, value.Alpha) end })
section:Textbox({ Name = "name", Flag = "name", Default = "default" })
section:Button({ Name = "apply", Callback = function() print(window.Flags.amount) end })
```

## API

| Метод | Результат / назначение |
| --- | --- |
| `UI.LoadAssets(options?)` | `{Font, BoldFont, Images, Errors}`; загрузка TTF и текстур, ошибки доступны в `Errors` |
| `UI:CreateWindow(options?)` | Окно; опции `Title`, `Assets`, `Font`, `BoldFont`, `TextSize` (минимум 12), `TextShadow` (по умолчанию true), `Resizable` (true), `Accent`, `Width`, `Height`, `MinWidth` (420), `MinHeight` (320), `MaxWidth` (1200), `MaxHeight` (1000), `Position`, `Parent`, `ToggleKey`, `DisplayOrder` |
| `window:Tab(name)` | Вкладка; `tab:Select()` выбирает её |
| `tab:Section({Name, Side, Height, Y})` | Секция слева (`left`) или справа (`right`); `Y` необязателен |
| `section:Toggle/Slider/Dropdown/Keybind/Colorpicker/Textbox(options)` | Элемент с `Get()` и `Set(value, silent?)` |
| `toggle:Keybind(options)` / `toggle:Colorpicker(options)` | Дополнительные элементы справа в строке; можно использовать оба вместе, каждый со своим `Flag` |
| `section:Bind(options)` / `toggle:Bind(options)` | Алиасы `Keybind` |
| `section:Colorbox(options)` / `toggle:Colorbox(options)` | Алиасы `Colorpicker` |
| `section:Label(text)` | `TextLabel`, текст можно менять через `.Text` |
| `section:Divider(text)` / `section:Space(px)` | Подзаголовок с линией / отступ |
| `section:Button({Name, Callback})` | Кнопка |
| `window.Flags[flag]` | Текущее значение; изменяйте через `Set`, а не прямой записью |
| `window:ExportConfig()` | Строка JSON |
| `window:ImportConfig(json, silent?)` | `true` или `false, error`; сначала проверяются все значения, затем применяются |
| `window:SaveConfig(name)` | Путь сохранённого файла; ошибки файловой системы выбрасываются |
| `window:LoadConfig(name)` | `true` или `false, error`; требует `readfile` |
| `window:SetVisible(boolean)` | Видимость |
| `window:SetSize(width, height)` | Изменение размера с ограничением диапазона и границ экрана; текст остаётся 12 px |
| `window:Destroy()` | Удаление GUI и отключение событий |

У каждого элемента должен быть уникальный `Flag`. Если он не указан, используется `tab/section/name`. `Callback` получает новое значение. `Set(value, true)` подавляет обычный callback. Бинд отдельно вызывает `OnActive(boolean)` при изменении активности, включая смену режима и выгрузку; этот сигнал не подавляется `silent`, чтобы не оставлять зависшее активное состояние. Создание обычных элементов не вызывает их callbacks. Для нескольких секций в колонке задавай `Height` под всё содержимое перед добавлением следующей секции; для точной раскладки можно указать `Y`.

Форматы значений: toggle — boolean; slider — число; dropdown — строка, multi — массив строк; textbox — строка; keybind — `{Key = "E", Mode = "toggle"}`; color — `{Color = Color3, Alpha = 1}`. Для `color:Set()` также можно передать один `Color3`. Слайдер округляет значение по `Step` и ограничивает диапазоном.

## Шрифты, ресурсы и совместимость

В `assets/` включены указанные пользователем TTF и PNG. Источники: [шрифты](https://github.com/aap27781-commits/hhhh), [текстуры](https://github.com/sametexe001/images). Используется текстура hue; слои насыщенности и яркости воспроизводятся штатными градиентами, чтобы палитра работала и без загрузки изображений. Исходные `saturation.png` и `value.png` приложены для замены или расширения.

`LoadAssets` использует `writefile`, `isfile`, `makefolder`, `isfolder`, `getcustomasset` (или `getsynasset`) и `game:HttpGet`. Если файлы уже есть в папке, повторная загрузка не нужна. Для TTF создаётся локальный `family.json` с regular/bold и затем `Font.new`. Возможность загрузить такой локальный font-family зависит от executor. Синхронные ошибки попадают в `Errors`; ошибки загрузки движком могут появляться только в Roblox console. В таком случае создавай окно без `Assets.Font` и `Assets.BoldFont`, чтобы использовать Arial/ArialBold. `Font` и `FontFace` описаны в [документации Roblox](https://create.roblox.com/docs/reference/engine/datatypes/Font).

Адаптер можно задать явно: `UI.LoadAssets({Folder = "clarity-ui/assets", HttpGet = fn, FileSystem = {Read = readfile, Write = writefile, Exists = isfile, MakeFolder = makefolder, IsFolder = isfolder, Asset = getcustomasset}})`. Для родителя GUI сначала используется `Parent`, затем доступный `gethui()`, затем `LocalPlayer.PlayerGui`. Библиотека не требует Drawing API. Настройки сохраняются только при вызове соответствующих методов.

## Проверка

Исходники 1.2.0 компилируются официальным Luau; пройдены 25 проверок поведения в имитации Roblox API, включая mouse/touch drag, resize с фиксацией верхнего левого угла, ограничения размера, пересчёт колонок, синхронизацию тени, закрытие popup, цвет, конфиги и отключение событий. Демонстрация создаёт 6 вкладок и 42 элемента. Это не запуск в Roblox: визуальное совпадение до пикселя и поддержка локальных TTF конкретным executor требуют проверки в нём. Скриншоты не показывают содержимое всех вкладок; вкладки за пределами показанных элементов заполнены примерами.

Шрифты и текстуры загружаются из https://github.com/tanchdenis/clarit/tree/main/assets. Видимая иконка resize удалена, возможность изменения размера сохранена. Узкие поля расширяются вместе с окном.

## Clarity ESP (отдельная версия)

`Clarity_ESP.lua` основан на Clarity(5).lua и добавляет Visuals → players с ESP и живым preview. Он отображает других игроков и не меняет их игровые объекты. Запуск:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/tanchdenis/clarit/main/Clarity_ESP.lua"))()
```

Порядок: Enabled с bind, Name, Skeleton, Weapon, Weapon Icon, Ammo bar и его тип, Ammo text, Box и его тип/размер, Box fill, Box glow, Corner Size (только для corner), Health Bar и его тип, Health Text. Health Text располагается Inside; отдельный выбор позиции удалён.

Рендерер бокса, полос, иконок, name shadow и адаптер данных перенесены из предоставленного vec2.su_RBLX_ClassicalServer_Rewrite.lua. Живой skeleton использует исходный WireframeHandleAdornment и пары костей vec2; в preview эти пары проецируются через его камеру. Сохранён исходный ViewportFrame из Clarity(5), его модель, вращение, zoom и emote-контролы. ESP поверх модели использует тот же профиль и рендерер. Данные preview демонстрационные; живые здоровье/оружие/патроны поступают из Humanoid, Tool или адаптера Game/Snap/Roster. Недоступные метаданные оружия не выдумываются.

Colorbox находятся в строках соответствующих переключателей. У Ammo bar и Health Bar один colorbox в Static и три в Dynamic/Gradient (слева направо: низкий, средний, полный запас). Прозрачность имени, текста, бокса и иконки применяется также к теням/обводкам; обводки полос повторяют прозрачность их палитры. Name: Tahoma Bold 12 px с shadow; остальной текст ESP и HP: Smallest Pixel 7 px с outline (Code — fallback при недоступном custom font).

Проверено официальным Luau compiler и в подключённом Roblox-клиенте: создание preview и overlay, режимы box/corner и bounding/static, расположение и видимость colorbox, прозрачность name shadow/box outline, создание native skeleton и отсутствие ошибок renderer. Адаптер Game/Snap/Roster требует проверки в соответствующей игре; текущая проверка использовала обычных Roblox-персонажей.

Distance добавлен после Weapon Icon, с colorbox и поддержкой исходного model preview. По умолчанию текст ESP (Name, Weapon, Distance, Ammo text, Health Text) имеет прозрачность 65% (Alpha 0.35). Фон и обводка Health/Ammo bar также имеют базовую прозрачность 65%, которая дополнительно учитывает прозрачность палитры; заливка полос и текст меню не изменены. Сохранённые конфиги сохраняют собственные значения цветов/Alpha.
