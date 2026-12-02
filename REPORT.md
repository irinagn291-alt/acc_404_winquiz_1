# WinQuiz 1 · Request #018704

WinQuiz 1 is a standalone Brazilian football history quiz for iPhone and iPad. Scratch account: `acc_404`. Bundle ID: `com.futebolquizbr.app`.

## Derby Radio

The duel opens on a Brazilian football radio desk. Pick a round on a numbered paper ticket. The radio dial shows the question position in a relaxed duel or counts down from 20 when the timer is enabled. Green and terracotta identify the competitors. At the handoff the ticket flips to the other colour before the second player takes over. The final scoreboard leads into a sports desk review with each answer, its source, the verification date, and its searchable question ID.

The first-launch sequence follows the ticket from the stands to the desk. A single ticket splits into two rival tickets, then the front ticket becomes a question. The gesture directly controls the outline, colour and layer positions in both directions. The three scenes can also be navigated with buttons. Skip is saved across launches. Reduce Motion uses static state changes. The final button starts an actual duel or opens the saved round.

## Languages

The app follows the device’s language selection by default and offers an override in Settings. US English is the base and the fallback. The supported locales are en-US, en-GB, en-CA, fr-CA, en-AU, de-DE, fr-FR, it-IT, nl-NL, ja-JP, ko-KR, sv-SE, da-DK, nb-NO, fi-FI, ar-SA, zh-Hant, pt-BR, and es. English and French variants share wording where appropriate and retain their regional number and date formats.

The bundled catalog includes 240 questions in twelve rounds and two curated packs. Question IDs and answer indices are stable across languages. The explicitly labelled optional Open Trivia DB import retains the provider’s English questions, while the app controls for that pack follow the selected language. Some catalog translations were produced locally and reviewed through sample questions and scripted integrity checks. Full native-speaker review of every translation is outstanding. The build contains an iOS widget extension and has no separate watchOS target.

## Acceptance evidence

The original Play screen was captured in en-US with the current question of the day in `Evidence/Home-baseline/iPhone-home-en-US-before-play.png`. The updated Play screen shares the radio desk’s palette and lettering, exposes the same-device duel beside the live progress, and puts the daily question before the tours and notebook. The wider masthead includes the hand-drawn receiver. Tours and the notebook share a compact paper menu. VoiceOver keeps the existing system navigation.

The original Derby Radio sound palette includes a short musical opening plus correct-answer, wrong-answer and handoff cues. The app respects the device’s silent setting and offers its own sound switch. QA diverts the cues to a timed event log. The four signals passed the offline PCM checks in `Evidence/Localization-checkpoint/radio-audio-offline.json`.

A sample review covered the opening tour and match facts about saves, goals and penalty shoot-outs. It corrected dropped match years, flipped results, inconsistent competition titles and a Korean privacy statement that had reversed where the optional download sends the IP address. This pass reused saved drafts and added written translations and corrections without running a local model or sending content to a third party.

`QA/radio.sh` runs the acceptance tests silently through the factory device pool and exports the UI captures outside the simulator. `QA/audit_tier.py` compares the actual compiled app and widget locales, visible names, content IDs, key coverage and answer indices. The icon files and Scratch identifiers were preserved.

The release build passed. Its app and widget each contain 174 catalog keys and 240 editorial questions in each of 19 languages. The built products, including compatibility locales, use the exact name WinQuiz 1. The iPhone test completed the daily question and captured the updated Play screen at `Evidence/Home-baseline/iPhone-home-en-US.png`. The current onboarding test passed and the clip is at `Evidence/Quality-iPhone/onboarding-morph.mov`.

| Acceptance check | Result |
| --- | --- |
| iPhone 18 Pro | 12 XCTest cases passed under iOS 27.2. The device opened Play in each of the 19 offered languages. |
| iPad Pro 13″ (M5) | Six XCTest cases passed under iPadOS 27.2. |
| Gameplay | Both devices completed a local duel at 800–600, recovered the queue and score after relaunch, opened the sports review and started a rematch. The timed dial also passed on both. |
| Onboarding | Both devices exercised the forward and slow reverse swipes, button navigation, Skip, relaunch after Skip and entry into a real duel. Intermediate frames and clips are saved for both devices. |
| Localized content | The German and Japanese duels opened real localized questions on both devices. The Russian system-language test fell back to US English. IDs, sources and answer indices match the pre-localization bank in the built app and widget. |
| Silent audio | All four cues appeared in both device logs. Gameplay audio was routed to the event journal during QA. |

The combined contact sheet and original frames are in `Evidence/Radio-review/`. Machine-readable release and system-language results are in `Evidence/Quality-localization-audit.json`, `Evidence/Quality-name-audit.json` and `Evidence/Quality-language-resolution.json`.

A separate native-speaker review of every translation remains open. The system-launch storyboard contains the exact name in the released build. The iPhone recording shows a brief dark launch interval before the visible onboarding header, so it provides no readable frame of the system storyboard itself.

## Редакция от 2 декабря 2026 года

- Офлайн-банк вырос до 240 вопросов в 12 турах. В карточке факта видны постоянный ID, дата проверки, краткое пояснение и ссылка на публикацию. Поиск по ID доступен в «Записной книжке» во всех пяти локалях заявки, en-GB, en-US, ar-SA, zh-Hant и pt-BR. Сохранены исходные 48 идентификаторов и индексы ответов.
- В дуэли игроки выбирают тур, по очереди отвечают на десять разных вопросов одинаковой редакционной сложности и передают устройство после первого хода. Очереди, выбранные ответы, позиция и раздельный счёт сохраняются локально. После дуэли можно переключаться между разборами обоих игроков, а в таблице результатов открывается история ответов каждого.
- Каждый тур доступен в одиночном режиме с таймером или без него. В «Записной книжке» показана доля правильных ответов по эпохам, открывается повтор вопросов с ошибками и собираются 12 значков за завершённые туры.
- Скрипт новой приёмки находится в `QA/winquiz.sh`. Он запускается через фабричный пул и сохраняет результаты в `Evidence/`. В выпускной сборке проверены приложение и расширение, а автономная проверка Swift/Foundation покрывает все 12 туров, очередь и очки после сериализации, разбор, точность, реванш и значки. Ссылки на первичные источники собраны в `SOURCES.md`.

### Результаты приёмки

На одноразовых симуляторах iPhone 18 Pro и iPad Pro 13″ (M5) под iOS 27.2 прошли по четыре теста, без сбоев. Прогоны выполнены через фабричный пул с выключенным звуком QA. На iPhone первая попытка выявила наследование идентификатора доступности на экране результатов. Повторный прогон после исправления прошёл полностью.

| Критерий | Подтверждение |
| --- | --- |
| Разные вопросы равной сложности | Проверка двух очередей по 10 вопросов из каждого из 12 туров, совпадающий уровень на каждой позиции и отсутствие общих ID. Полная дуэль в интерфейсе обоих устройств. |
| Восстановление очереди и счёта | Проверка после завершения приложения в середине первого хода и повторного запуска перед передачей устройства. |
| Поиск спорного факта | Карточка `wq-01-01` открылась по ID во всех пяти локалях на обоих устройствах. Проверены текст вопроса и дата. |
| Реванш, спокойный режим, точность и значки | Модель проверила ответы без таймера, включение и исключение ошибок из реванша, расчёт точности и выдачу значка. В интерфейсе обоих устройств открыт реванш после итогов дуэли. |

Результаты и снимки находятся в `Evidence/WinQuiz-iPhone-rerun/` и `Evidence/WinQuiz-iPad/`. Выпускная сборка сохранена в логе `Evidence/WinQuiz-device-build.log`. Файлы иконок сверены побайтово с исходным архивом.

## Исходный отчёт Futebol Quiz BR · 14.4


Нативный универсальный продукт на SwiftUI, iOS/iPadOS 17.6+. Версия 1.4.4 (144). Бесплатно, без рекламы, покупок, собственного сервера и трекинга.

## Реализовано

- 48 оригинальных вопросов: клубы, сборная, легенды, дерби. Полные тексты вопросов, варианты и интерфейс на EN, PT-BR, ES, DE, FR, IT; локализованные метаданные в `Store/` и `InfoPlist.xcstrings`.
- Раунды по 10 вопросов, перемешивание вопросов и вариантов, 20 секунд на вопрос, защита от повторного ответа, начисление очков, автоматический пропуск при истечении срока. Таймер продолжает учитывать время после выхода из приложения.
- Восстановление раунда после перезапуска, полный разбор ответов после завершения, история последних 300 раундов, постоянный личный рекорд.
- Два самостоятельных событийных пакета по 10 вопросов: «Классика Сан-Паулу» и «Рио и сборная», с локализованными названиями и редакционным календарём в бандле (`Pacotes.json`).
- Вопрос дня, серия дней, 28-дневный турнир: сумма лучших результатов четырёх категорий, до 5600 очков. Границы сезона UTC согласованы с допустимым периодом Game Center (28 дней). Рекорды хранятся независимо от ограниченного размера истории.
- Дуэль на одном устройстве: одинаковые 10 вопросов для обоих игроков, передача устройства, индивидуальные результаты, итог. На iPad — две панели дуэлей и двухколоночные варианты ответов.
- Game Center: добровольный вход, приглашения, пошаговые матчи, передача вопросов и результатов, очередь неотправленных ходов с повторной синхронизацией, исход матча, выход из матча и рейтинг друзей. После первичного согласия соединение восстанавливается при следующем запуске.
- Отдельное расширение WidgetKit: small, medium, large; accessory inline/circular/rectangular для Lock Screen. Вопрос дня, сезон, серия, категории, переход к лиге друзей и викторине дерби. Данные из App Group и бандла, без сети. В приложении есть галерея размеров виджетов.
- Локальные уведомления после объяснения и согласия: вопрос дня в 19:00, редакционный quiz-weekend в первую субботу месяца в 10:00, доступный ход после синхронизации Game Center. Отказ в разрешении оставляет игру доступной.
- Опциональный импорт футбольных вопросов Open Trivia DB: запрос без ключа, обработка кодов API и ошибок сети, ограничение частоты, base64-декодирование, фильтрация, устранение дублей и локальное хранение. Английский контент выделен в отдельный явно обозначенный пакет; весь экран такого раунда на английском, выбранный язык приложения сохраняется. Фоновая проверка через BGAppRefreshTask включается отдельно.
- Настройка языка, удаление локального прогресса, описание приватности и источников; адаптация к Dynamic Type и VoiceOver, прокручиваемые экраны, увеличенная контрастность зелёных кнопок.
- Оригинальная иконка 1024×1024 RGB без альфа-канала. Создана встроенным image_gen; итоговый промпт — `Resources/IconPrompt.txt`, файл — `Resources/Assets.xcassets/AppIcon.appiconset/Emblema.png`.

## Проект и артефакты

- `FutebolQuizBR.xcodeproj`, shared scheme `VerdeMente`; конфигурации `CampoDebug` / `CampoRelease`.
- Пять production Swift-файлов в `Sources/`; один QA Swift-файл в `QA/Prova.swift`.
- App ID: `com.futebolquizbr.app`; App Group: `group.com.futebolquizbr.app`; виджет имеет отдельный extension target.
- Итоговый device-архив: `Build/FutebolQuizBR-Final.xcarchive`. Неподписанный; не предназначен для установки до настройки signing.
- Успешная компиляция окончательного app/extension/UI-test bundle для симулятора: `Evidence/TestBundleFinal.xcresult`; итоговый archive result: `Evidence/ArchiveFinalProduct.xcresult`, лог `Evidence/archive-final-product.log`.
- `Evidence/archive-audit.json`: arm64, 6 локализаций в app/extension, privacy manifest, отсутствие персональных путей в архиве.
- `Evidence/static-audit.json`: свежие UUID, отсутствие найденных совпадений UUID с другими проектами и следов машины в исходниках/ресурсах.
- `Evidence/logic-probe.json`: прошедшая проверка доменной логики на Swift/Foundation. Это отдельная проверка логики, не подмена iOS UI QA.
- `Evidence/api-probe.json`: настоящий запрос Open Trivia DB, HTTP 200, response_code 0, получено 50 вопросов.

## QA

**Нативная приёмка не завершена. UI-тесты на iPhone/iPad и снимки экранов не выполнены.** Два задания были поставлены в штатную очередь `gf/genesis/simulator_pool.py`, но не получили устройство до остановки ожидания. После остановки собственных процессов simulator_pool не осталось; каталоги `Evidence/Phone/` и `Evidence/Tablet/` не созданы. Успешную компиляцию тестового bundle нельзя считать прохождением тестов.

Подтверждено:

- Итоговый device archive успешно собран (`Evidence/archive-final-product.log`).
- Полный XCTest bundle для симулятора успешно скомпилирован (`Evidence/test-bundle-final.log`).
- Swift/Foundation-проверка прошла: 48 вопросов × 6 языков, 2 событийных пакета, очки, срок ответа, сериализация, защита от дублей, сохранность рекорда сезона, границы UTC и сброс просроченного widget-кэша (`Evidence/logic-probe.json`). Это проверка доменной логики на хосте, не iOS UI QA.
- Проверены состав и отсутствие персональных путей в app/extension и итоговом архиве (`Evidence/archive-audit.json`).
- Реальный Open Trivia DB запрос: HTTP 200, response_code 0, 50 спортивных вопросов без ключа (`Evidence/api-probe.json`). Это проверка API с хоста, не тест импорта через UI.

Для продолжения подготовлены `QA/Prova.swift` и `QA/qa.sh`. Скрипт запускается целиком через simulator_pool; все команды устройств используют `GF_SIMULATOR_UDID`, тесты — `-destination id=... -parallel-testing-enabled NO`. После выполнения он экспортирует xcresult и изображения до выхода из симулятора. При наличии совпадающего хеша используется заранее собранный тестовый bundle в `Build/TestWarmup/`; иначе выполняется новая сборка. Все промежуточные сборки находятся вне ZIP исходников.

Статус также сохранён в `Evidence/qa-status.json`.

## Точные ограничения и решения

1. Нет подписи и доступа к настройкам App Store Connect/двум тестовым Apple-аккаунтам. SDK-интеграция Game Center реализована, но фактический сетевой матч двух игроков и серверный рейтинг ещё требуют проверки на настроенном подписанном приложении. Параметры leaderboard приведены в `SOURCES.md`. Симуляторная/unsigned сборка не выдаёт выдуманные онлайн-результаты.
2. Open Trivia DB не обещает бразильскую категорию, переводы или календарь матчей. Основной бразильский контент поэтому находится в бандле. Импорт остаётся английской дополнительной практикой; партия может не содержать новых подходящих вопросов.
3. Подтверждённый календарь матчей не предоставлен источниками. Большая викторина и уведомления используют честно обозначенный редакционный календарь, а не выдуманные даты матчей.
4. Индивидуальное ТЗ исключает Live Activity для коротких раундов: активности не запускаются, ключ поддержки false. Требуемые виджеты реализованы отдельным extension — это необходимое SDK-исключение из общего правила об одном app target. Третий target — только XCTest runner.
5. APNs entitlement и `remote-notification` задекларированы по регламенту. Серверных push и обещаний real-time нет; токен APNs не запрашивается. CloudKit, камера, микрофон, геолокация, HealthKit, календарь и ATT не используются.
6. Публикация и платные действия не выполнялись. Публичные URL поддержки/приватности и signing на стороне владельца не выдумывались.

Обоснования, лицензия и первичные источники: `SOURCES.md`.
