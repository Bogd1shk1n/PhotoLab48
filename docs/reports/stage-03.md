# Отчёт по Этапу 3 — Интерфейс и фирменный стиль

**Дата:** 24.12.2026  
**Статус:** UI-макет готов; сборка в CI и визуальная проверка на iPhone ещё не выполнялись.

## 1. Что реализовано

- **Направление интерфейса:** экран камеры в стилистике штатной камеры iOS 27 — плавающие полупрозрачные элементы, настраиваемые верхние виджеты, категории виджетов Basic / Manual / Settings, панель виджетов, выезжающая снизу, кнопка панели управления справа от затвора, зум 0.5×/1×/5×, строка режимов. Использована собственная дизайн-система Photo Lab 48; это не пиксельная копия интерфейса Apple.
- **Дизайн-система:** цвета (графит/чёрный, белый, янтарный акцент), типографика, стеклянные поверхности `plGlass`, стиль кнопок, заголовок шита, карточка секции.
- **Экран камеры:**
  - верхняя панель: бренд «PHOTO LAB 48», строка состояния (режим · объектив · разрешение), переключатель SIMPLE/PRO, кнопка переключения камеры (пока toast-заглушка);
  - верхние виджеты: вспышка, таймер, разрешение, формат и добавляемые из панели ручные/сервисные виджеты;
  - заглушка предпросмотра (честно подписана «подключается на Этапе 4»), сетка третей, уровень горизонта, рамка фокуса, гистограмма в Pro;
  - Pro-панель быстрых параметров: ISO, выдержка, EV, баланс белого, фокус; нажатие открывает шит выбора значений;
  - зум 0.5×/1×/5× и кнопка фиксации объектива;
  - нижняя панель: миниатюра галереи, круглая кнопка спуска, кнопка панели виджетов справа от затвора;
  - строка режимов: АВТО, РУЧНОЙ, ПОРТРЕТ, МАКРО, НОЧЬ, ДЛИННАЯ, БРЕКЕТ, HDR, СЕРИЯ, ТАЙМЕР; выбор «РУЧНОЙ» включает Pro.
- **Шиты:**
  - панель виджетов (три категории, переключатели);
  - выбор параметра Pro (ISO/выдержка/EV/ББ/фокус);
  - настройки Photo Lab 48 (разделы «Съёмка», «Объективы», «Инструменты», «Управление», «Файлы и серия», «О приложении»);
  - заглушка галереи без фиктивных снимков.
- **Иконка Photo Lab 48:** сгенерирована программно (PowerShell/System.Drawing), 1024×1024 и 9 iPhone-размеров, без альфа-канала; скругление выполняет iOS. Сюжет: металлический обод, тёмная линза, лепестки диафрагмы, янтарный фирменный контур. Исходник генератора — `tools/generate-icon.ps1`.
- **LaunchScreen:** `LaunchLogo` (1x/2x/3x, скруглённый вариант с прозрачными углами), `LaunchBackground`, `Info.plist` → `UILaunchScreen` с `UIImageName` и `UIColorName`.
- **Политика 24 Мп:** в UI оставлен отдельным пунктом в списке разрешений (12 / 24 / 48 / Макс / Авто); по умолчанию выбран **48 Мп**, и режим 48 Мп никогда не уменьшается до 24 Мп. 24 Мп — только отдельный выбор.

## 2. Какие файлы созданы и изменены

**Новые Swift-файлы:**
- `PhotoLab48/Core/DesignSystem/PLDesignSystem.swift`
- `PhotoLab48/Features/Camera/CameraModels.swift`
- `PhotoLab48/Features/Camera/CameraHomeView.swift`
- `PhotoLab48/Features/Camera/WidgetTrayView.swift`
- `PhotoLab48/Features/Camera/ParameterSheetView.swift`
- `PhotoLab48/Features/Camera/SettingsSheetView.swift`
- `PhotoLab48/Features/Camera/GalleryPlaceholderView.swift`
- `PhotoLab48/Features/Camera/Components/ViewfinderPlaceholderView.swift`
- `PhotoLab48/Features/Camera/Components/TopWidgetBar.swift`
- `PhotoLab48/Features/Camera/Components/ProQuickBar.swift`
- `PhotoLab48/Features/Camera/Components/ZoomSelector.swift`
- `PhotoLab48/Features/Camera/Components/ShutterBar.swift`
- `PhotoLab48/Features/Camera/Components/ModeStrip.swift`

**Ассеты и инструмент:**
- `PhotoLab48/Resources/Assets.xcassets/AppIcon.appiconset/` — 9 PNG + `Contents.json`
- `PhotoLab48/Resources/Assets.xcassets/LaunchLogo.imageset/` — 3 PNG + `Contents.json`
- `PhotoLab48/Resources/Assets.xcassets/LaunchBackground.colorset/Contents.json`
- `tools/generate-icon.ps1`

**Изменены:**
- `PhotoLab48/App/AppRootView.swift` — показывает `CameraHomeView`
- `PhotoLab48/Info.plist` — `UILaunchScreen` с логотипом и цветом
- `project.yml` — добавлен `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`
- `README.md`, `docs/ARCHITECTURE.md`
- `docs/reports/stage-03.md` (этот файл)

## 3. Что работает

- В UI-макете (после сборки и установки) должны работать: переключение Simple/Pro, выбор объектива и его фиксация, выбор режима, изменение разрешения/формата/вспышки/таймера, открытие панели виджетов и включение/отключение виджетов, открытие шитов параметров ISO/выдержки/EV/ББ/фокуса, открытие настроек, открытие заглушки галереи, toast-подсказки о том, что камера/съёмка появятся на Этапе 4.
- Должны отображаться иконка на домашнем экране и LaunchScreen-логотип при запуске.

## 4. Что проверено

- Локально: структура файлов, корректность JSON всех `Contents.json` (5 файлов), корректность XML `Info.plist`, размеры и форматы 12 PNG-ассетов, отсутствие случайных CJK-символов в текстовых файлах.
- **Не проверено:** компиляция Swift (на Windows нет Xcode), запуск GitHub Actions, установка на iPhone, визуальная вёрстка на реальном экране, отображение иконки и LaunchScreen на устройстве.

## 5. Обнаруженные ограничения и риски

- Swift-код Этапа 3 не компилировался; при первом CI-прогоне возможны ошибки типов/API, которые нужно исправить по логу.
- Интерфейс вдохновлён iOS 27 Camera, но не является точной копией: использованы собственные цвета, логотип и элементы; это осознанное решение (чужой проприетарный интерфейс и фирменные элементы Apple не воспроизводятся).
- В макете кнопки управления камерой пока не подключены к AVFoundation: изменения разрешения, формата, ISO и т.п. меняют только UI-состояние.
- Переключатели в «Настройках» (кроме сетки, гистограммы и уровня) — визуальные; подключение на Этапах 4–8.
- Иконка сгенерирована без исходников Apple; при желании можно заменить на финальную версию без изменения кода.
- Bundle ID `com.photolab48.app` всё ещё требует сверки с сертификатом/профилем Feather.

## 6. Что осталось сделать

1. Пользователю: загрузить обновлённое содержимое `PhotoLab48/` в GitHub-репозиторий и запустить workflow `Build unsigned IPA`.
2. Прислать результат сборки и лог при ошибке; после исправлений — скачать IPA, подписать в Feather и установить на iPhone 15 Pro Max (iOS 27).
3. Проверить по чек-листу из README: иконка, LaunchScreen, экран камеры, Simple/Pro, виджеты, параметры, настройки, режимы; прислать скриншоты/замечания по вёрстке.
4. После визуальной приёмки — переходить к Этапу 4: реальная `AVCaptureSession`, предпросмотр, переключение объективов, базовая съёмка.

## Источники дизайн-ориентира (публичные сообщения об iOS 27/26)

- Hi-Tech Mail: «Камера с виджетами и обновленная „Погода“: раскрыты функции iOS 27» — https://hi-tech.mail.ru/news/147607-raskryty-funkcii-ios-27
- 3uTools (по Bloomberg/MacRumors): «iOS 27 to Bring Customizable Camera App…» — https://www.3u.com/news/details/14949/ios-27-to-bring-customizable-camera-app-tweaks-to-weather-safari-and-liquid-glass
- MacRumors: «iOS 26 Camera App: New Features and Design Changes» — https://www.macrumors.com/guide/ios-26-camera-app
