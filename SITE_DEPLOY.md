# Публикация сайта Midnight Fishing на GitHub Pages

Сайт — это папка `docs/` (готовая статика для GitHub Pages). Страница: **https://wertik141.github.io/midnight-fishing/**

## 1. Что уже готово в репозитории

| Файл | Зачем |
|---|---|
| `docs/` | сам сайт: `index.html`, `site-data.js`, `assets/`, `robots.txt`, `sitemap.xml`, `404.html`, `.nojekyll` — GitHub Pages раздаёт эту папку напрямую |
| `site_src/` | исходники сайта: `style.css`, `body.html`, `app.js`, `config.json`, шаблон |
| `tests/site_dump.gd` | выгружает контент игры (рыбы, удочки, наживки, локации…) в `tests/site_data.json` |
| `tools/build_site.js` | собирает `index.html` (локально) и `docs/` (для хостинга) + SEO-файлы |
| `tools/prepare_images.ps1` | сжимает скриншоты в `assets/web/*.jpg` |
| `site_src/og.html` | карточка для соцсетей и Google (`docs/assets/og-image.jpg`, 1200×630) |

## 2. Репозиторий и пуш

Репозиторий уже создан: **https://github.com/wertik141/midnight-fishing** (ветка `main`, remote `origin` настроен).
Чтобы отправить изменения вручную:

```powershell
git push -u origin main
```

Git Credential Manager откроет браузер — войди в GitHub, и код уедет в репозиторий.
Если Git попросит имя/почту: `git config --global user.name "wertik141"` и `git config --global user.email "твой@email"`.

## 3. GitHub Pages (уже включён)

1. Репозиторий → **Settings → Pages**.
2. **Build and deployment → Source**: `Deploy from a branch`, ветка `main`, папка `/docs`.
3. После каждого пуша в `main` GitHub сам пересобирает сайт за 1–2 минуты.
4. Адрес сайта: **https://wertik141.github.io/midnight-fishing/**

## 4. Кнопка «Скачать» (GitHub Releases)

GitHub не принимает в git файлы больше 100 МБ, а `build/MidnightFishing.exe` весит ~105 МБ, поэтому он лежит не в репозитории, а в **Releases**:

1. Репозиторий → **Releases → Create a new release**.
2. Tag: `v1.0.0`, заголовок: `Midnight Fishing 1.0.0`.
3. Прикрепи к релизу файл `build/MidnightFishing.exe` (имя ассета должно быть ровно `MidnightFishing.exe`).
4. **Publish release**.

После этого кнопка «Скачать» на сайте ведёт на
`https://github.com/wertik141/midnight-fishing/releases/latest/download/MidnightFishing.exe` и работает.

## 5. Чтобы сайт попал в Google

Уже сделано в `docs/`:

- `robots.txt` с разрешением индексации и ссылкой на sitemap;
- `sitemap.xml` с картой сайта и картинками;
- `canonical`, Open Graph, Twitter Card, `og-image.jpg` 1200×630;
- микроразметка Schema.org: `VideoGame`, `WebSite`, `FAQPage`;
- осмысленный `<title>` и `description`, семантичные заголовки, `lang="ru"`, favicon;
- быстрые сжатые картинки, шрифты с `preload`, адаптив под телефоны.

Шаги в Google Search Console (займёт 5 минут):

1. Зайди на **https://search.google.com/search-console** → **Добавить ресурс** → тип **Префикс URL** → `https://wertik141.github.io/midnight-fishing/`.
2. Подтверди владение способом **HTML-тег**: скопируй значение `content="..."` из тега `google-site-verification`.
   - Впиши его в `site_src/config.json` в поле `"googleVerification": "..."` (можно вставить как сам токен, так и имя файла `googleXXXX.html`).
   - Пересобери и запушь:
     ```powershell
     node tools/build_site.js
     git add docs site_src/config.json
     git commit -m "Add Google verification"
     git push
     ```
   - Нажми **Проверить** в Search Console.
3. **Файлы Sitemap** → добавь `sitemap.xml` → **Отправить**.
4. **Проверка URL** → вставь `https://wertik141.github.io/midnight-fishing/` → **Запросить индексирование**.
5. Индексация обычно занимает от нескольких дней до 2–3 недель. Ускорить можно ссылками на сайт из других мест (README репозитория, соцсети, форумы).
6. По желанию: **Яндекс.Вебмастер** → добавь сайт → токен в `"yandexVerification"` в `site_src/config.json` → пересобери.

## 6. Как обновлять сайт

```powershell
# 1) если менялся контент игры — перевыгрузить данные (нужен Godot 4.8)
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/site_dump.gd

# 2) собрать локальную версию (index.html в корне) и docs/ для хостинга
node tools/build_site.js

# 3) закоммитить и запушить — Pages из папки docs/ обновится сам
git add docs index.html site-data.js site_src
git commit -m "Update site"
git push
```

Локальный просмотр: просто открой `index.html` в корне проекта (двойной клик) — он работает без интернета и сервера.
