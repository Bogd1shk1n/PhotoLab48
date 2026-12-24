# Photo Lab 48 — архитектура проекта

**Версия:** 0.1 (Этап 2)  
**Статус:** Этап 3 — интерфейс и фирменный стиль (UI-макет); реальная камера подключается на Этапе 4.  
**Целевая платформа:** iPhone 15 Pro Max, iOS 27 (минимальная версия развёртывания — iOS 17.0, новые API закрываются `if #available`).  
**Способ доставки:** сборка unsigned `.ipa` в GitHub Actions → подпись и установка на устройстве через Feather с имеющимся сертификатом.

Связанный документ: техническое исследование `research-photo-lab-48-2026-12-24.md` (в папке чата; при переносе проекта в репозиторий рекомендуется положить копию в `docs/`).

---

## 1. Принципы

1. **Никаких фиктивных настроек.** Каждый элемент управления либо меняет состояние `AVCaptureDevice`/`AVCapturePhotoSettings`, либо явно помечен как дисплейный инструмент (гистограмма, zebra, peaking и т.п.).
2. **Никакой интерполяции вместо реального разрешения.** Разрешение — только из `supportedMaxPhotoDimensions`; фактический результат сверяется по `resolvedSettings.photoDimensions` и пикселям сохранённого файла.
3. **Возможности — в runtime.** `CapabilityResolver` определяет для текущего объектива и активного формата: доступные разрешения, форматы, ProRAW/RAW, вспышку, depth, диапазоны ISO/выдержки, WB, лимит брекета. UI строится по этой матрице, а не по предположениям.
4. **Молчаливая адаптация под объектив.** Пользователь не получает модальных предупреждений о том, что 0,5× или 5× не поддерживают 48 Мп. Приложение просто применяет максимум возможного для выбранного объектива и восстанавливает профиль при возврате.
5. **Оригинал неприкосновенен.** RAW/ProRAW и исходные JPEG/HEIC сохраняются как есть; обработка LUT, портретное размытие, HDR-склейка и экспорт создают отдельные файлы или sidecar-правки.
6. **UI не знает об AVFoundation.** Экраны и вьюмодели работают с доменными моделями и командами; доступ к сессии — только через `CameraEngine`.
7. **Один источник истины для состояния камеры.** Все изменения параметров проходят через контроллеры и публикуются в `CameraState`; KVO/уведомления устройства синхронизируют состояние.

---

## 2. Гибридный движок объективов

Публичный AVFoundation не позволяет одновременно иметь плавный виртуальный зум и полный ручной контроль на `builtInTripleCamera`: тройная камера не поддерживает `ExposureMode.custom`, ручной брекетинг, произвольную фиксацию фокуса и WB. Поэтому `LensManager` реализует две рабочие модели:

| | `virtualAuto` | `physicalPro` |
|---|---|---|
| Устройство | `builtInTripleCamera` | `builtInUltraWideCamera` / `builtInWideAngleCamera` / `builtInTelephotoCamera` |
| Назначение | Auto / Simple: плавный зум 0,5–5×, авто-выбор объектива | Pro / Manual: полный ручной контроль, 48 Мп, ручной брекетинг |
| Ручные параметры | Недоступны (ограничение Apple) | Доступны |
| Профиль | Общий профиль Auto | Отдельный профиль на каждый физический объектив |
| Цифровой зум | Разрешён пользователем | По умолчанию выключен (`videoZoomFactor = 1.0`) |

**Правила переходов:**

- В `virtualAuto` пользователь может выбрать 0,5×/1×/5× и зафиксировать модуль. При попытке изменить ручной параметр (ISO, выдержка, EV в custom-режиме, ручной фокус, WB, брекетинг) `LensSwitchCoordinator` сохраняет текущий профиль, переключает сессию на физический объектив, соответствующий активному модулю, и загружает его профиль.
- В `physicalPro` переключение объектива — реконфигурация сессии: `beginConfiguration()` → замена `AVCaptureDeviceInput` → выбор формата под целевое разрешение → `commitConfiguration()`. Возможна короткая пауза превью; это документированный компромисс.
- После возврата к полностью автоматическому режиму сессия возвращается на `builtInTripleCamera`.
- Ключ профиля — `deviceType` + `uniqueID` физического устройства; `modelID` используется как запасной ключ для переноса между одинаковыми моделями. `localizedName` и `position` ключом не являются.

---

## 3. Разрешение, форматы, 24 и 48 Мп

### 3.1. Конвейер выбора разрешения

1. Профиль объектива хранит **желаемое** значение: `auto`, `12`, `24`, `48`, `max`.
2. `CapabilityResolver` получает `activeFormat.supportedMaxPhotoDimensions` и выбирает конкретный `CMVideoDimensions`:
   - `48` → 8064×6048, если есть в списке; иначе максимальный доступный;
   - `24` → 5712×4284, если нативный путь доступен; иначе 48 Мп → 24 Мп downscale (вариант A по умолчанию, до отдельного решения); если 48 Мп нет — максимум доступный;
   - `12` → 4032×3024 или ближайший поддерживаемый;
   - `max` → максимальный по площади;
   - `auto` → 12 Мп; 24 Мп на основной — только если нативный путь подтверждён runtime.
3. `FormatSelector` выбирает активный формат, в котором есть нужный размер и выполнены остальные требования (например, 48 Мп — только на wide, `.photo` preset).
4. `PhotoCaptureService` перед сессией задаёт `photoOutput.maxPhotoDimensions`, `maxPhotoQualityPrioritization`, при входе в режим вызывает `setPreparedPhotoSettingsArray`; на каждый кадр создаёт новый `AVCapturePhotoSettings` с `maxPhotoDimensions` и `photoQualityPrioritization`.
5. `ActualDimsVerifier` после захвата сверяет `resolvedSettings.photoDimensions` и фактические пиксели файла (ImageIO). Если результат меньше запрошенного — сохраняется фактический размер, интерфейс показывает его; апскейл запрещён.

### 3.2. Политика 24 Мп (только для отдельного выбора «24 Мп»)

**Важно:** режим 48 Мп не проходит через эту политику и никогда не уменьшается до 24 Мп. Выбор «48 Мп» на основной камере — это захват 8064×6048 и сохранение файла в 48 Мп; downscale до 24 Мп выполняется только тогда, когда пользователь явно выбрал «24 Мп».

- **Вариант A (принят по умолчанию для режима 24 Мп):** если нативный 24 Мп через AVFoundation недоступен, использовать 48 Мп → 24 Мп downscale и явно помечать такой кадр в метаданных приложения и в информации о снимке («24 Мп, получено из 48 Мп»). Это не интерполяция и не выдача 12 Мп за 24 Мп.
- **Вариант B:** 24 Мп доступно только при нативном захвате; иначе пункт показывает только 12/48. 
- **Вариант C:** 24 Мп только через deferred photo delivery и Photos (требует доступа к медиатеке).

До Этапа 6 политика может быть изменена; код `ResolutionManager` изолирует её в одном месте.

### 3.3. Форматы

- `JPEG`, `HEIF/HEIC` — через `AVVideoCodecKey` и `processedFileType`.
- `Apple ProRAW` — DNG через `fileDataRepresentation()`; 48 Мп только main 1×; на остальных — 12 Мп.
- `Bayer RAW` — только если `availableRawPhotoPixelFormatTypes` содержит подходящий формат для физической камеры; DNG через `fileDataRepresentation()`.
- `RAW + processed` — по `isRawPhoto`; для ProRAW предпочтителен один DNG с встроенным превью.
- Числовое качество JPEG в публичном API не документировано: используем `photoQualityPrioritization`; точное качество — только отдельным экспортом с перекодированием и пометкой.
- Цветовое пространство — `activeColorSpace` устройства (sRGB / P3) до старта сессии.

---

## 4. Модули и папки

Целевая структура репозитория (папки добавляются по мере этапов; на Этапе 2 создан только минимальный каркас):

```text
PhotoLab48/
├── project.yml                         # XcodeGen-описание проекта
├── README.md
├── docs/
│   ├── ARCHITECTURE.md                 # этот документ
│   └── reports/                        # отчёты по этапам
├── .github/workflows/build-ipa.yml     # сборка unsigned IPA
└── PhotoLab48/
    ├── App/                            # точка входа, AppRootView
    ├── Features/                       # SwiftUI-фичи (появляются на Этапах 3–8)
    │   ├── Camera/
    │   ├── Gallery/
    │   ├── Settings/
    │   └── Presets/
    ├── Core/
    │   ├── Models/                     # доменные модели, без AVFoundation в UI
    │   ├── CameraEngine/               # AVCaptureSession, PhotoOutput, VideoDataOutput
    │   ├── CaptureControls/            # Exposure/Focus/WB/Flash/Lock
    │   ├── LensManager/                # virtualAuto / physicalPro
    │   ├── ResolutionManager/          # FormatSelector, CapabilityResolver, ActualDimsVerifier
    │   ├── PreviewAnalysis/            # Metal/vImage: гистограмма, zebra, peaking, LUT-превью
    │   ├── PhotoProcessing/            # RAW, LUT, portrait depth, HDR, focus stack
    │   ├── FileManager/                # CaptureStore, PhotoLibraryExporter, MetadataService
    │   ├── PresetManager/              # профили объективов, пресеты, импорт/экспорт
    │   └── DesignSystem/               # цвета, типографика, компоненты
    ├── Resources/
    │   └── Assets.xcassets/
    └── Info.plist
```

### Ответственность слоёв

- **Features / UI** — только представление и ввод. Никаких импортов `AVFoundation` в SwiftUI-экранах. Вьюмодели вызывают команды `CameraEngine` и подписываются на `CameraState`.
- **Core/CameraEngine** — владеет `AVCaptureSession`, `AVCapturePhotoOutput`, `AVCaptureVideoDataOutput`, `AVCaptureDeviceInput`; конфигурация и переключение — на последовательной очереди/actor. Обрабатывает `wasInterrupted`, `interruptionEnded`, `runtimeError`, уход в фон и восстановление.
- **Core/CaptureControls** — `ExposureController`, `FocusController`, `WhiteBalanceController`, `FlashController`, `ParameterLockService`; работают с текущим `AVCaptureDevice` и KVO-значениями.
- **Core/LensManager** — discovery, `LensDescriptor`, переключение `virtualAuto` ↔ `physicalPro`, сохранение/загрузка профилей.
- **Core/ResolutionManager** — выбор формата, разрешения, адаптация под объектив, проверка фактических размеров.
- **Core/PreviewAnalysis** — кадры `AVCaptureVideoDataOutput` (420f, preview-sized, `alwaysDiscardsLateVideoFrames = true`) → Metal; оверлеи и LUT-предпросмотр не участвуют в `AVCapturePhotoOutput`.
- **Core/PhotoProcessing** — обработка после захвата; оригиналы не перезаписываются; тяжёлые операции — вне главного потока.
- **Core/FileManager** — запись в `Documents/Captures/...`, sidecar-правки, экспорт в Photos (add-only/read-write), автоименование, контроль свободного места.
- **Core/PresetManager** — JSON-профили объективов, пользовательские пресеты, F1–F3, импорт/экспорт, LUT-ссылки.

---

## 5. Потоки данных и состояние

```text
SwiftUI (CameraHome) → CameraViewModel (@MainActor)
        │  команды: setISO, setShutter, switchLens, capture...
        ▼
CameraEngine (actor / serial queues)
        │  AVFoundation: device, session, photoOutput, videoDataOutput
        ├── KVO / notifications → CameraState (AsyncStream)
        ├── AVCapturePhotoCaptureDelegate → PhotoProcessing → CaptureStore
        └── AVCaptureVideoDataOutput → PreviewAnalysis → OverlayState / Histogram
        ▼
PresetManager (профили/пресеты) ←→ FileManager (оригиналы, галерея)
```

### Ключевые модели

- `CameraState`: активный объектив, режим, разрешение/формат, ISO/выдержка/EV, WB, фокус, замки, состояние сессии, thermal, статус захвата.
- `LensDescriptor`: физический/виртуальный, `deviceType`, `uniqueID`, отображаемое увеличение, capabilities.
- `LensCapabilities`: доступные размеры, форматы, ProRAW/RAW, вспышка, depth, диапазоны ISO/выдержки, WB, лимит брекета, стабилизация.
- `CaptureRequest`: объектив, разрешение, формат, экспозиция, фокус, WB, вспышка, таймер, LUT, метаданные.
- `CaptureResult`: фактические размеры, формат, размер файла, путь, `resolvedSettings`, ошибки.
- `LensProfile` (Codable, schemaVersion): желаемые значения по каждому физическому объективу.
- `UserPreset` (Codable, schemaVersion): рецепт настроек + ссылка на LUT.
- `GalleryItem`: id, файл, миниатюра, метаданные, оригинал/обработанная версия, sidecar.

### Конкурентность

- Swift 6, строгая модель изоляции: UI — `@MainActor`; сессия и управление устройством — выделенный actor/последовательная очередь; анализ и запись — фоновые очереди.
- Capture delegate обрабатывает колбэки последовательно; для серии — ограниченная очередь и backpressure.
- 48 Мп/ProRAW не копируются лишний раз: `fileDataRepresentation()` пишется на диск сразу; обработка — по требованию.
- `photoProcessingTimeRange` и `captureReadiness` используются для индикации готовности затвора; `thermalState` — для ограничения нагрузки.

---

## 6. Хранение

| Что | Где | Формат |
|---|---|---|
| Оригиналы снимков | `Documents/Captures/YYYY/MM/` | `.jpg`, `.heic`, `.dng` — без изменений |
| Правки/обработка | рядом с оригиналом | `<имя>.edit.json` (параметры, LUT, ссылка); обработанные копии — отдельными файлами |
| Профили объективов | `Application Support/PhotoLab48/Profiles/` | JSON, ключ `deviceType` + hash(`uniqueID`), schemaVersion |
| Пресеты | `Application Support/PhotoLab48/Presets/` | JSON, schemaVersion |
| LUT | `Application Support/PhotoLab48/LUTs/` | `.cube` |
| Миниатюры | `Caches/Thumbnails/` | отдельные файлы |
| UI-настройки | `UserDefaults` | Simple/Pro, раскладка, F1–F3, последние выборы |
| Системная медиатека | Photos Framework | только по явному выбору пользователя; add-only или read-write |

При удалении приложения пользовательские оригиналы в `Documents` удаляются вместе с контейнером; для долгосрочного хранения предусмотрен экспорт в Photos и файлы.

---

## 7. Инструменты контроля и LUT

- Простое превью: `AVCaptureVideoPreviewLayer` + SwiftUI-оверлеи.
- Профессиональное превью: `AVCaptureVideoDataOutput` → Metal `PreviewCompositor`: LUT, false color, zebra, peaking, clipping, гистограмма/RGB-гистограмма.
- Все инструменты — только дисплейные. `AVCapturePhotoOutput` получает данные сенсора независимо; в готовый снимок оверлеи не попадают.
- LUT применяется к экспортируемой копии JPEG/HEIF; оригинал и RAW/ProRAW остаются нетронутыми. Сравнение «оригинал/обработка» — через sidecar.
- Горизонт: `AVCaptureDevice.RotationCoordinator` (основной источник) + CoreMotion для шкалы крена; ARKit не используется.
- При `thermalState = .serious` — снижение частоты/отключение тяжёлых проходов; при `.critical` — предупреждение.

---

## 8. Инфраструктура сборки

- Источник: репозиторий GitHub. Публичный репозиторий — стандартные macOS-раннеры бесплатны; приватный на GitHub Free — в пределах включённого compute ($12/мес, macOS $0.062/мин), лимит артефактов 500 МБ.
- CI: `.github/workflows/build-ipa.yml`, раннер `xcode-27` (Xcode 27.1). Если метка раннера недоступна в аккаунте — заменить на `macos-26` (Xcode 26.6); для Этапа 2 это допустимо, для API iOS 27 понадобится Xcode 27.
- Xcode-проект генерируется XcodeGen из `project.yml` (`xcodegen generate`), чтобы не хранить вручную `project.pbxproj`.
- Сборка: `xcodebuild archive` с `CODE_SIGNING_ALLOWED=NO`, `CODE_SIGNING_REQUIRED=NO`, `CODE_SIGN_IDENTITY=""`, `DEVELOPMENT_TEAM=""`; упаковка `Payload/PhotoLab48.app` в `PhotoLab48-unsigned.ipa`; артефакт хранится 7 дней.
- Подпись и установка: Feather на iPhone с имеющимся сертификатом; CI-подпись не требуется. Bundle ID по умолчанию — `com.photolab48.app`; если профиль в Feather выпущен на другой App ID, поменять `PRODUCT_BUNDLE_IDENTIFIER` в `project.yml` или указать совместимый Bundle ID при подписи в Feather.
- Проверка этапа: CI собирает IPA → артефакт скачан → Feather подписывает и устанавливает → приложение запускается на iPhone 15 Pro Max под iOS 27.

---

## 9. Границы Этапа 2

**Входит:** структура репозитория, архитектурный документ, `project.yml`, `Info.plist`, минимальный SwiftUI-каркас с тёмным экраном-заглушкой (не камера), AccentColor, CI-сборка unsigned IPA, README с инструкцией установки через Feather, отчёт этапа.

**Не входит:** реальная камера, предпросмотр, ручные настройки, иконка приложения, дизайн-система и экраны (Этапы 3–6).

---

## 10. Интерфейс и фирменный стиль (Этап 3)

- **Визуальное направление:** вдохновлено камерой iOS 27 (по публичным данным: настраиваемые верхние виджеты, категории Basic / Manual / Settings, панель виджетов, выезжающая снизу, элементы управления рядом с кнопкой спуска, сохранение привычной компоновки). Используется собственная дизайн-система Photo Lab 48, а не пиксельная копия интерфейса Apple.
- **Дизайн-система:** `Core/DesignSystem/PLDesignSystem.swift` — цвета (`PLColor`: графит/чёрный, белый, янтарный акцент), шрифты (`PLFont`), «стеклянные» поверхности `plGlass`, заголовок шита `PLSheetHeader`, карточка секции `PLSectionCard`.
- **Главный экран:** `Features/Camera/CameraHomeView.swift` — полноэкранный предпросмотр (заглушка до Этапа 4), верхняя панель с брендом, переключатель Simple/Pro, верхние виджеты (`TopWidgetBar`), в Pro — быстрые параметры ISO / выдержка / EV / ББ / фокус (`ProQuickBar`), зум 0.5×/1×/5× с замком объектива (`ZoomSelector`), кнопка галереи, затвор и кнопка панели виджетов (`ShutterBar`), строка режимов (`ModeStrip`).
- **Виджеты:** `WidgetTrayView` — три категории Basic / Manual / Settings; включённые виджеты показываются в верхней панели. В Simple показываются только основные; в Pro — все включённые.
- **Параметры Pro:** `ParameterSheetView` — выбор значений ISO, выдержки, EV, ББ, фокуса (пока UI-состояние, не подключено к устройству).
- **Настройки:** `SettingsSheetView` — разделы «Съёмка», «Объективы», «Инструменты», «Управление», «Файлы и серия», «О приложении». Сетка, гистограмма и уровень синхронизированы с UI-состоянием предпросмотра; остальные переключатели — визуальный макет до Этапов 4–8.
- **Заглушки:** `GalleryPlaceholderView` — экран галереи без фиктивных снимков; `ViewfinderPlaceholderView` — тёмный предпросмотр с подписью «подключается на Этапе 4», сеткой третей, уровнем горизонта, рамкой фокуса и гистограммой в Pro.
- **Иконка и LaunchScreen:** `Assets.xcassets/AppIcon.appiconset` (1024×1024 + все iPhone-размеры, без альфа-канала; скругление выполняет iOS), `LaunchLogo.imageset` (скруглённый логотип 1x/2x/3x), `LaunchBackground.colorset`; `Info.plist` → `UILaunchScreen` с `UIImageName=LaunchLogo` и `UIColorName=LaunchBackground`. Генератор: `tools/generate-icon.ps1`.
- **Политика 24 Мп в UI:** пункт «24 Мп» остаётся отдельным выбором в списке разрешений (12 / 24 / 48 / Макс / Авто); по умолчанию выбран «48 Мп», и режим 48 Мп никогда не уменьшается до 24 Мп. 24 Мп — только отдельный режим, по политике раздела 3.2.

## 11. Открытые вопросы

1. **Bundle ID / App ID сертификата в Feather.** Уточнить у пользователя: на какой Bundle ID выпущен профиль; если он фиксированный — подставить в `project.yml`.
2. **Политика 24 Мп.** По умолчанию используется вариант A; окончательно подтвердить до Этапа 6.
3. **Метка раннера.** Проверить при первом запуске CI: `xcode-27` или fallback `macos-26`.
4. **Сертификат Feather.** Тип (paid development / free personal / distribution), срок действия и UDID устройства; от этого зависит только подпись вне CI, не архитектура.
