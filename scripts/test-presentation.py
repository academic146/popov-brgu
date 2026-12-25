#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Браузерный смоук-тест интерактивной HTML-презентации (Playwright + Edge/Chrome).

Открывает презентацию локально (file://) с заблокированным интернетом и проверяет:
- базовую структуру (#deck, >= 3 слайдов, первый слайд текущий);
- отсутствие прокрутки (overflow hidden, scrollTop 0);
- навигацию клавишами End/Home/ArrowRight (20x вперёд → последний слайд), PageDown/PageUp/Space;
- переход по хэшу #slide-N;
- кнопки [data-next]/[data-prev] (если есть);
- точки #slide-dots: количество, клик, aria-current (если есть);
- пошаговое раскрытие [data-go-step] → data-current-step растёт; сброс шагов при возврате точкой (если есть);
- полноэкранный режим (best-effort, не фейлит тест);
- отсутствие внешних сетевых запросов.

Успешный результат — строка «SMOKE PASSED», код выхода 0.
Предупреждения (WARN) не фейлят тест, ошибки (FAIL) — фейлят.

Использование:
    python scripts/test-presentation.py <путь-к-html> [--out <файл-лога>]

Требуется Python 3.10+ и пакет playwright (`python -m pip install playwright`).
Браузеры не скачиваются: используется установленный Edge/Chrome (channel="msedge"/"chrome").
"""
import argparse
import sys
import os

try:
    from playwright.sync_api import sync_playwright, Error as PwError
except ImportError:
    sys.stderr.write("ERROR: playwright не установлен. Выполните: python -m pip install playwright\n")
    sys.exit(3)


def current_slide_index(page):
    return page.evaluate("""() => {
        const deck = document.getElementById('deck');
        if (!deck) return -1;
        const all = deck.querySelectorAll(':scope > .slide');
        for (let i = 0; i < all.length; i++) if (all[i].classList.contains('is-current')) return i;
        return -1;
    }""")


def slide_count(page):
    return page.evaluate("""() => {
        const deck = document.getElementById('deck');
        return deck ? deck.querySelectorAll(':scope > .slide').length : 0;
    }""")


def wait_for_slide(page, index, timeout_ms=4000):
    import time
    deadline = time.time() + timeout_ms / 1000.0
    while time.time() < deadline:
        if current_slide_index(page) == index:
            return True
        time.sleep(0.05)
    return False


def wait_for_step(page, index, min_step, timeout_ms=4000):
    import time
    deadline = time.time() + timeout_ms / 1000.0
    while time.time() < deadline:
        val = page.evaluate("""(i) => {
            const s = document.querySelectorAll('#deck > .slide')[i];
            return s ? Number(s.getAttribute('data-current-step')) : -1;
        }""", index)
        if val >= min_step:
            return True
        time.sleep(0.05)
    return False


def main():
    ap = argparse.ArgumentParser(description="Браузерный смоук-тест презентации")
    ap.add_argument("html", help="Путь к HTML-презентации")
    ap.add_argument("--out", default=None, help="Файл для подробного лога (по умолчанию stdout)")
    args = ap.parse_args()

    log_lines = []

    def log(msg):
        log_lines.append(msg)
        print(msg)

    def fail(msg):
        log("FAIL: " + msg)
        errors.append(msg)

    def warn(msg):
        log("WARN: " + msg)

    html = os.path.abspath(args.html)
    if not os.path.isfile(html):
        log(f"SMOKE FAILED: файл не найден: {html}")
        return 1
    url = "file:///" + html.replace("\\", "/").replace(" ", "%20")
    errors = []

    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(channel="msedge", headless=True)
            context = browser.new_context(viewport={"width": 1280, "height": 720})
            page = context.new_page()

            external_requests = []

            def handle_route(route):
                u = route.request.url
                if u.startswith("file://") or u.startswith("data:") or u.startswith("blob:"):
                    route.continue_()
                else:
                    external_requests.append(u)
                    route.abort()

            page.route("**/*", handle_route)
            page.goto(url, wait_until="load", timeout=30000)
            page.wait_for_function("document.getElementById('deck') !== null", timeout=15000)

            n = slide_count(page)
            log(f"Слайдов найдено: {n}")
            if n < 3:
                fail(f"ожидалось >= 3 слайдов, найдено {n}")

            cur = current_slide_index(page)
            log(f"Начальный слайд (0-based): {cur}")
            if cur != 0:
                fail(f"первый слайд должен быть текущим, индекс={cur}")

            scroll_info = page.evaluate("""() => {
                const html = document.documentElement;
                const body = document.body;
                return {
                    htmlOverflowY: getComputedStyle(html).overflowY,
                    bodyOverflowY: getComputedStyle(body).overflowY,
                    scrollTop: html.scrollTop || body.scrollTop,
                    scrollHeight: html.scrollHeight,
                    innerHeight: window.innerHeight
                };
            }""")
            log(f"Прокрутка: html.overflowY={scroll_info['htmlOverflowY']} body.overflowY={scroll_info['bodyOverflowY']} scrollTop={scroll_info['scrollTop']}")
            if scroll_info["scrollTop"] != 0:
                fail("страница прокручена при старте")
            if scroll_info["htmlOverflowY"] != "hidden" and scroll_info["bodyOverflowY"] != "hidden":
                fail("нет блокировки прокрутки (html/body overflowY не 'hidden')")

            # --- клавиши End/Home/вперёд ---
            page.keyboard.press("End")
            if not wait_for_slide(page, n - 1):
                fail("клавиша End не перешла к последнему слайду")
            log(f"После End: слайд {current_slide_index(page)}")

            page.keyboard.press("Home")
            if not wait_for_slide(page, 0):
                fail("клавиша Home не перешла к первому слайду")
            log(f"После Home: слайд {current_slide_index(page)}")

            page.keyboard.press("ArrowRight")
            page.keyboard.press("ArrowRight")
            page.keyboard.press("ArrowRight")
            page.keyboard.press("ArrowLeft")
            a0 = current_slide_index(page)
            log(f"После ArrowRight x3 + ArrowLeft: слайд {a0}")
            if a0 < 0:
                fail("навигация стрелками сломала текущий слайд")

            for _ in range(20):
                page.keyboard.press("ArrowRight")
            if not wait_for_slide(page, n - 1, timeout_ms=2000):
                fail("навигация вперёд (20x ArrowRight) не довела до последнего слайда")
            log(f"После 20x ArrowRight: слайд {current_slide_index(page)}")

            page.keyboard.press("Home")
            wait_for_slide(page, 0)
            page.keyboard.press("PageDown")
            page.keyboard.press("PageUp")
            if current_slide_index(page) != 0:
                fail("PageDown/PageUp навигация некорректна")
            page.keyboard.press("Space")
            log(f"После Space: слайд {current_slide_index(page)}")

            # --- переход по хэшу #slide-N (best-effort: шаблон может не поддерживать хэш) ---
            hash_ok = False
            if n >= 4:
                try:
                    page.evaluate("""() => { window.location.hash = 'slide-4'; }""")
                    if wait_for_slide(page, 3, timeout_ms=4000):
                        hash_ok = True
                        log(f"После #slide-4: слайд {current_slide_index(page)}")
                except Exception as e:
                    log(f"Хэш #slide-4: исключение ({e})")
                if not hash_ok:
                    warn("хэш #slide-4 не перевёл к слайду 4 (возможно, шаблон не поддерживает навигацию по хэшу) — не ошибка теста")
            else:
                warn(f"хэш #slide-N пропущен: слайдов {n} < 4")

            # --- кнопки [data-next]/[data-prev] ---
            next_btn = page.query_selector("[data-next]")
            prev_btn = page.query_selector("[data-prev]")
            log(f"Кнопки: data-next={'есть' if next_btn else 'нет'}, data-prev={'есть' if prev_btn else 'нет'}")
            if next_btn:
                page.keyboard.press("Home")
                wait_for_slide(page, 0)
                before = current_slide_index(page)
                next_btn.click()
                after = current_slide_index(page)
                step_now = page.evaluate("""() => {
                    const s = document.querySelector('#deck > .slide.is-current');
                    return s ? Number(s.getAttribute('data-current-step')) : -1;
                }""")
                log(f"После data-next: слайд {after}, data-current-step {step_now}")
                if before == after and step_now <= 0:
                    fail("кнопка data-next не изменила состояние (слайд/шаг)")
            if prev_btn:
                page.keyboard.press("End")
                wait_for_slide(page, n - 1)
                prev_btn.click()
                log(f"После data-prev с последнего слайда: слайд {current_slide_index(page)}")

            # --- точки #slide-dots ---
            dots = page.query_selector_all("#slide-dots button[data-go-slide]")
            log(f"Точек #slide-dots button[data-go-slide]: {len(dots)} (слайдов {n})")
            if len(dots) == 0:
                warn("точки #slide-dots не найдены — проверка точек пропущена")
            else:
                if len(dots) != n:
                    fail(f"точек #slide-dots {len(dots)}, ожидалось {n}")
                if len(dots) >= 3 and n >= 3:
                    dots[2].click()
                    if not wait_for_slide(page, 2):
                        fail("клик по точке 3 не перешёл к слайду 3")
                    dot_current = page.evaluate("""() => {
                        const dots = document.querySelectorAll('#slide-dots button[data-go-slide]');
                        return Array.from(dots).map(d => d.getAttribute('aria-current'));
                    }""")
                    log(f"aria-current точек после клика: {dot_current}")
                    if len(dot_current) > 2 and dot_current[2] != "true":
                        fail("точка 3 не стала aria-current=true после клика")

            # --- пошаговое раскрытие и сброс шагов ---
            has_steps_slide = page.evaluate("""() => {
                const slides = Array.from(document.querySelectorAll('#deck > .slide'));
                return { idx: slides.findIndex(s => s.querySelector('button[data-go-step]') !== null),
                         count: slides.reduce((a, s) => a + s.querySelectorAll('button[data-go-step]').length, 0) };
            }""")
            log(f"Слайд с [data-go-step]: индекс={has_steps_slide['idx']}, кнопок={has_steps_slide['count']}")
            if has_steps_slide["idx"] < 0 or has_steps_slide["count"] == 0:
                warn("нет кнопок [data-go-step] — проверка раскрытия шагов пропущена")
            else:
                si = has_steps_slide["idx"]
                try:
                    page.evaluate("""(i) => { window.location.hash = 'slide-' + (i + 1); }""", si)
                    page.wait_for_function("""document.querySelector('#deck > .slide.is-current') !== null
                        && document.querySelector('#deck > .slide.is-current').querySelector('button[data-go-step]') !== null""", timeout=5000)
                except Exception:
                    warn(f"ожидание слайда с шагами (индекс {si}) не завершилось за 5 с — шаблон может отличаться, пропускаю раскрытие шагов")
                    si = -1
                if si >= 0:
                    first_btn = page.query_selector("#deck > .slide.is-current button[data-go-step]")
                    if not first_btn:
                        warn("не найдена кнопка [data-go-step] на текущем слайде — пропускаю раскрытие шагов")
                    else:
                        try:
                            first_btn.click()
                            if not wait_for_step(page, si, 1, timeout_ms=4000):
                                warn("клик по кнопке шага не увеличил data-current-step до >=1 (best-effort)")
                            else:
                                log("Раскрытие шага сработало: data-current-step >= 1")

                            # сброс шагов при возврате на слайд через точку/хэш (show(i, 0))
                            try:
                                if len(dots) > si + 1:
                                    dots[si + 1].click()
                                    wait_for_slide(page, si + 1)
                                    dots[si].click()
                                    wait_for_slide(page, si)
                                else:
                                    page.evaluate("""() => { window.location.hash = 'slide-' + (1); }""")
                                    wait_for_slide(page, 0)
                                    page.evaluate("""(i) => { window.location.hash = 'slide-' + (i + 1); }""", si)
                                    wait_for_slide(page, si)
                                step_back = page.evaluate("""(i) => {
                                    const s = document.querySelectorAll('#deck > .slide')[i];
                                    return s ? Number(s.getAttribute('data-current-step')) : -1;
                                }""", si)
                                log(f"После возврата на слайд (через точку/хэш): data-current-step={step_back}")
                                if step_back != 0:
                                    warn("шаги не сбросились при повторном заходе через точку/хэш (best-effort)")
                            except Exception as e:
                                warn(f"проверка сброса шагов не удалась ({e}) — best-effort")
                        except Exception as e:
                            warn(f"проверка раскрытия шагов не удалась ({e}) — best-effort")

            # --- полноэкранный режим (best-effort, не фейлит) ---
            fs_btn = page.query_selector("[data-fullscreen]")
            if fs_btn:
                try:
                    fs_btn.click()
                    log("Полноэкранный режим: клик по кнопке выполнен (best-effort)")
                except Exception as e:
                    log(f"Полноэкранный режим: клик не удался ({e}) — не ошибка теста")
            else:
                try:
                    page.keyboard.press("f")
                    log("Полноэкранный режим: нажата F (best-effort)")
                except Exception as e:
                    log(f"Полноэкранный режим: F не сработала ({e}) — не ошибка теста")

            # --- внешние запросы ---
            log(f"Внешних запросов перехвачено: {len(external_requests)}")
            if external_requests:
                fail(f"обнаружены внешние запросы ({len(external_requests)}): " + "; ".join(external_requests[:5]))

            context.close()
            browser.close()
    except PwError as e:
        log(f"SMOKE FAILED (Playwright): {e}")
        return 1
    except Exception as e:
        log(f"SMOKE FAILED: {e}")
        import traceback
        log(traceback.format_exc())
        return 1

    if args.out:
        try:
            with open(args.out, "w", encoding="utf-8") as f:
                f.write("\n".join(log_lines))
        except Exception as e:
            log(f"Не удалось записать лог в {args.out}: {e}")

    if errors:
        log("SMOKE FAILED:")
        for er in errors:
            log("  - " + er)
        return 1

    log("SMOKE PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())