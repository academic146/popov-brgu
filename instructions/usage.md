# Как пользоваться проектом

## 1. Требования

- **OpenCode** (настольное приложение) — для работы с навыками и ассистентом.
- **Python 3.10+** — только для сборки презентаций через навык `interactive-presentations` (`scripts/build.bat`). Если Python нет, используйте ручную сборку HTML по `skills/interactive-presentations/references/direct-html.md`.
- **Браузер** (Edge, Chrome, Firefox) — для просмотра готовых HTML-презентаций.
- **Microsoft Edge или Google Chrome** — для экспорта PDF скриптом `scripts/export-pdf.ps1`.

## 2. Открытие проекта

1. Запустите OpenCode и откройте как рабочую папку корень проекта — папку, где лежат `README.md` и `opencode.json`.
   Если приложение уже запущено, закройте лишние окна и откройте эту папку заново (либо перетащите её в окно приложения).
2. Конфигурация `opencode.json` подключает:
   - навыки из папки `skills/` (`lecture-builder` и `interactive-presentations`);
   - провайдера `cloudru` (модель по умолчанию `cloudru/gigachat4`, GigaChat 4 708B); API-ключ вводится в интерфейсе OpenCode (команда `/connect`).
3. Проверьте, что навыки доступны: в новой сессии упомяните `@lecture-builder` или `@interactive-presentations`. Если сессия была открыта до изменения конфигурации, создайте новую сессию или выполните `/reload`.

## 3. Создание лекции и презентации (навык `lecture-builder`)

Навык описан в `skills/lecture-builder/SKILL.md`. Он работает с папками дисциплин.

### Подготовка материалов дисциплины

Для дисциплины «Введение в МиР» уже есть папка `Введение в МиР/`:

```
Введение в МиР/
  README.md                    описание дисциплины
  plan.md                      план курса
  templates/
    style.md                   правила стиля преподавателя (пополняется по правкам)
    lecture-template.md        шаблон текста лекции
    presentation-template.html каркас HTML-презентации
    etalon-presentation.html   эталонная презентация (пример стиля)
  sources/                     документы преподавателя (PDF, DOCX, методички)
  images/                      изображения преподавателя
  labs/                        лабораторные работы и оборудование
  output/                      готовые лекции и презентации
```

Положите свои материалы в `sources/`, `images/` и `labs/`. Форматы описаны в README внутри этих папок.

### Запрос ассистенту

В чате OpenCode укажите навык и задание, например:

> @lecture-builder Составь лекцию на тему «Датчики в мехатронных системах» для дисциплины «Введение в МиР», 8–10 слайдов, с изображениями и привязкой к лабораторным работам.

Ассистент:
1. уточнит тему и объём (если данных мало);
2. найдёт актуальные источники и прочитает ваши материалы из папок дисциплины;
3. напишет текст лекции по шаблону `templates/lecture-template.md`;
4. обновит/учтёт стиль из `templates/style.md` и эталон;
5. соберёт HTML-презентацию по каркасу `templates/presentation-template.html` (одно окно без прокрутки, пошаговое раскрытие блоков);
6. сохранит результат в `Введение в МиР/output/`:
   - `lecture-<тема>.md` — текст лекции;
   - `presentation-<тема>.html` — презентация;
   - `lecture-<тема>.meta.json` — метаданные (тема, источники, лабораторные, файлы).

Если вы надиктовали текст в стороннем приложении — вставьте его в чат с пометкой, куда он относится: ассистент встроит текст дословно и оформит.

### Новая дисциплина

1. Создайте папку с названием дисциплины в корне проекта.
2. Внутри создайте `templates\`, `sources\`, `images\`, `labs\`, `output\`.
3. Скопируйте `templates\lecture-template.md`, `templates\presentation-template.html` и `templates\style.md` из `Введение в МиР\templates\`.
4. При наличии эталона положите его в `templates\etalon-presentation.html`.
5. Дальше работайте в этой папке, называя дисциплину в запросе.

## 4. Сборка презентации из JSON-плана (навык `interactive-presentations`)

Навык собирает автономный HTML-файл из JSON-плана: пошаговые схемы, вкладки, сравнение, раскрываемые ответы.

- Схема плана: `skills/interactive-presentations/references/plan.md`
- Пример плана: `skills/interactive-presentations/references/example.json`

### Через ассистента

> @interactive-presentations Собери презентацию по плану `plan.json` в файл `output/presentation.html`.

### Через скрипт (без ассистента)

Из корня проекта в PowerShell:

```powershell
.\scripts\build.bat .\skills\interactive-presentations\references\example.json .\example-test.html
```

Или через PowerShell-обёртку:

```powershell
.\scripts\build-presentation.ps1 .\путь\к\plan.json .\путь\к\итогу.html
```

- Первый аргумент — путь к JSON-плану (обязательный).
- Второй аргумент — путь к итоговому `.html` (необязательный). Если не указан, файл создаётся рядом с планом с тем же именем и расширением `.html`.
- Для сборки нужен Python 3.10+. Если `python` не установлен, используйте `skills/interactive-presentations/references/direct-html.md`.

### Экспорт готовой HTML-презентации в PDF

Скрипт использует установленный локально Microsoft Edge или Google Chrome (без Python и без интернета). Каждый слайд и каждый шаг раскрытия выводятся отдельной страницей 16:9.

```powershell
.\scripts\export-pdf.ps1 ".\Введение в МиР\output\presentation-1-kto-takoy-mehatronik.html"
```

PDF сохраняется рядом с HTML с тем же именем. Можно указать второй аргумент — путь к PDF.

## 5. Где смотреть готовый пример

- `Введение в МиР/output/presentation-1-kto-takoy-mehatronik.html` — интерактивная презентация лекции №1 (10 слайдов).
- `Введение в МиР/output/presentation-1-kto-takoy-mehatronik.pdf` — та же презентация в PDF для сдачи/печати.
- `Введение в МиР/output/lecture-1-kto-takoy-mehatronik.md` — текст лекции.
- `Введение в МиР/output/lecture-1-kto-takoy-mehatronik.meta.json` — метаданные.
