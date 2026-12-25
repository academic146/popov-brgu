# Лекции ИИ — интерактивные лекции и презентации для преподавателя вуза

**Автор:** Попов Вячеслав Юрьевич, к.т.н., доцент, БрГУ (Братский государственный университет).

Проект автоматизирует подготовку учебных материалов: ИИ-ассистент в OpenCode пишет текст лекции по актуальным источникам и материалам преподавателя и собирает к ней автономную интерактивную HTML-презентацию. Презентация открывается локально в браузере без интернета, без прокрутки страницы и без внешних зависимостей.

Демонстрационный результат по дисциплине «Введение в профессиональную карьеру "Мехатроника и робототехника"» (лекция №1 «Кто такой мехатроник и робототехник»):

- `Введение в МиР/output/presentation-1-kto-takoy-mehatronik.html` — интерактивная презентация (10 слайдов, пошаговое раскрытие блоков);
- `Введение в МиР/output/presentation-1-kto-takoy-mehatronik.pdf` — та же презентация в PDF для сдачи;
- `Введение в МиР/output/lecture-1-kto-takoy-mehatronik.md` — текст лекции (улучшенная версия);
- `Введение в МиР/output/lecture-1-kto-takoy-mehatronik.draft.md` — исходный черновик до литературной обработки;
- `Введение в МиР/output/lecture-1-kto-takoy-mehatronik.meta.json` — метаданные (источники, параметры, файлы).

## Структура проекта

Все пути в проекте — относительные от корня проекта (папки, где лежат этот `README.md` и `opencode.json`).

```
Итоговый проект Попов БрГУ/          корень проекта
├── README.md                         этот файл: описание, запуск, тестирование, публикация
├── opencode.json                     конфигурация OpenCode: провайдер cloudru (GigaChat), модель, навыки
├── .gitignore
├── instructions/                     инструкции
│   ├── README.md                     индекс инструкций
│   ├── usage.md                      как пользоваться: запуск, лекция, презентация, PDF
│   ├── testing.md                    как тестировать: автопроверка, чек-листы
│   └── compliance.md                 матрица «требование → где реализовано → чем проверено»
├── roles/                            роли участников процесса
│   └── README.md
├── skills/                           навыки (skills) OpenCode
│   ├── README.md
│   ├── lecture-builder/SKILL.md      основной навык написания лекций и презентаций
│   └── interactive-presentations/    сборка интерактивных HTML-презентаций из JSON-плана
├── scripts/                          скрипты
│   ├── check-project.ps1             автоматическая проверка структуры, ссылок и HTML
│   ├── build.bat                     запуск сборки презентации из JSON-плана
│   ├── build-presentation.ps1        PowerShell-обёртка над build.py
│   ├── export-pdf.ps1                экспорт HTML-презентации в PDF (Edge/Chrome)
│   └── test-presentation.py          браузерный смоук-тест презентации (Playwright + Edge/Chrome)
└── Введение в МиР/                   демонстрационная дисциплина
    ├── README.md                     описание дисциплины и её структуры
    ├── plan.md                       план курса лекций
    ├── templates/                    style.md, lecture-template.md, presentation-template.html, etalon-presentation.html
    ├── sources/                      документы преподавателя (README.md + ваши файлы)
    ├── images/                       изображения преподавателя (README.md + ваши файлы)
    ├── labs/                         лабораторные работы и оборудование (README.md + ваши файлы)
    └── output/                       готовые лекции, презентации, PDF и метаданные
```

## Требования

- **OpenCode** — для работы ассистента и навыков.
- **Python 3.10+** — для сборки презентаций из JSON-плана через `interactive-presentations` (`scripts/build.bat`). Если Python нет, используйте ручную сборку HTML по `skills/interactive-presentations/references/direct-html.md`.
- **Браузер** (Edge, Chrome, Firefox) — для просмотра HTML-презентаций.
- **Microsoft Edge или Google Chrome** — для экспорта PDF скриптом `scripts/export-pdf.ps1`.
- **Playwright для Python** (необязательно) — только для автоматического браузерного смоук-теста `scripts/test-presentation.py`: `python -m pip install playwright`. Используется уже установленный Edge/Chrome, браузеры скачивать не нужно.

## Быстрый старт

1. Откройте в OpenCode **корень проекта** — папку, в которой лежат `README.md` и `opencode.json`. Если приложение уже открыто в другой папке, откройте этот проект заново.
2. Конфигурация `opencode.json` автоматически подключит навыки из `skills/`, провайдера `cloudru` и модель по умолчанию `cloudru/gigachat4` (GigaChat 4 708B). API-ключ Cloud.ru вводится в интерфейсе OpenCode (команда `/connect`).
3. Проверьте демонстрацию: откройте в браузере файл `Введение в МиР/output/presentation-1-kto-takoy-mehatronik.html` или его PDF-версию.
4. Для новой лекции напишите ассистенту, например:
   > @lecture-builder Составь лекцию на тему «Датчики в мехатронных системах» для дисциплины «Введение в МиР», 8–10 слайдов, с изображениями и привязкой к лабораторным работам.
5. Подробные инструкции — в [instructions/usage.md](instructions/usage.md).

## Как это работает

- **`lecture-builder`** — основной навык: читает план и материалы дисциплины (`sources/`, `images/`, `labs/`), ищет свежие источники, пишет лекцию, передаёт текст на литературную пост-обработку в DeepSeek V4.1 Flash 1214 Free (`opencode/deepseek-v4.1-flash-free`), собирает HTML-презентацию по шаблонам дисциплины и сохраняет файлы в `output/` папки дисциплины. Правки стиля накапливаются в `templates/style.md`.
- **`interactive-presentations`** — генератор интерактивных HTML-презентаций из JSON-плана: пошаговые схемы, вкладки, сравнение, раскрываемые ответы. Схема плана — `skills/interactive-presentations/references/plan.md`, пример — `references/example.json`, сборщик — `scripts/build.py`.
- **`scripts/build.bat`** — запуск сборки из JSON-плана без ассистента.
- **`scripts/export-pdf.ps1`** — печать HTML-презентации в PDF через локальный Edge/Chrome: каждый слайд и каждый шаг раскрытия — отдельная страница 16:9.
- **`scripts/check-project.ps1`** — автоматическая проверка проекта.
- **`scripts/test-presentation.py`** — автоматический браузерный смоук-тест презентации (навигация, шаги раскрытия, hash, отсутствие внешних запросов).

## Запуск и тестирование

Все команды выполняются из корня проекта (папки с `README.md`) в PowerShell.

### Автоматическая проверка

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-project.ps1
```

Ожидаемый результат — `CHECK PASSED`, код выхода `0`.

### Сборка тестовой презентации из примера (нужен Python 3.10+)

```powershell
.\scripts\build.bat .\skills\interactive-presentations\references\example.json .\example-test.html
```

Откройте `example-test.html` в браузере и проверьте слайды, шаги, раскрываемый ответ и навигацию с клавиатуры. Файл `example-test.html` можно удалить после проверки (он в `.gitignore`).

### Браузерный смоук-тест демонстрационной презентации (необязательно)

```powershell
python -m pip install playwright
python .\scripts\test-presentation.py ".\Введение в МиР\output\presentation-1-kto-takoy-mehatronik.html"
```

Ожидаемый результат — `SMOKE PASSED`, код выхода `0`.

### Экспорт демонстрационной презентации в PDF

```powershell
.\scripts\export-pdf.ps1 ".\Введение в МиР\output\presentation-1-kto-takoy-mehatronik.html"
```

PDF сохранится рядом с HTML. Полный чек-лист проверки — в [instructions/testing.md](instructions/testing.md).

## Публикация на GitHub

- **Название проекта:** «Лекции ИИ — интерактивные лекции и презентации для преподавателя вуза».
- **Автор:** Попов Вячеслав Юрьевич, к.т.н., доцент, БрГУ.
- **Репозиторий:** `https://github.com/<ваш-логин>/<название-репозитория>` — заглушка, замените её на ссылку после публикации.
- Локальный git-репозиторий уже инициализирован, первый коммит сделан (ветка `main`).

Как выложить проект на GitHub (нужны браузер, Git for Windows и несколько минут):

1. Зарегистрируйтесь на GitHub и создайте **пустой публичный репозиторий** (например, `lectures-ai`), **не** добавляя README, .gitignore и лицензию — иначе возникнет конфликт с уже готовым локальным репозиторием.
2. Установите Git for Windows: https://git-scm.com/download/win (подойдут настройки по умолчанию). Если планируете коммитить от себя, один раз задайте имя и почту:
   ```
   git config --global user.name "Попов Вячеслав Юрьевич"
   git config --global user.email "<ваша-почта>"
   ```
3. Откройте PowerShell в папке проекта (в Проводнике: Shift + правый клик по папке → «Открыть окно PowerShell здесь») и выполните:
   ```
   git remote add origin https://github.com/<ваш-логин>/<название-репозитория>.git
   git push -u origin main
   ```
   При первом `push` GitHub попросит вход: логин и **Personal Access Token** вместо пароля (GitHub → Settings → Developer settings → Personal access tokens → Fine-grained tokens; дайте токену доступ к созданному репозиторию).
4. После загрузки замените ссылку-заглушку в этом README на адрес репозитория и отправьте правку:
   ```
   git add README.md
   git commit -m "Обновить ссылку на репозиторий"
   git push
   ```
5. **Презентация (PDF) для сдачи:** приложите `Введение в МиР/output/presentation-1-kto-takoy-mehatronik.pdf` (374 КБ, лимит 30 МБ).

Если ставить Git не хочется, файлы можно загрузить через веб-интерфейс GitHub (Add file → Upload files), но тогда история коммитов не сохранится.

## Лицензии и источники

Шрифт Inter в `skills/interactive-presentations/assets/` распространяется по лицензии SIL Open Font License (`Inter-OFL.txt`). Источники лекции №1 перечислены в `Введение в МиР/output/lecture-1-kto-takoy-mehatronik.meta.json` и в конце текста лекции.
