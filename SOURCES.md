# Sources and implementation decisions

Checked 15 November 2026. The 48 bundled questions are original wording about historical facts. They are not live results, current player counts, fixtures or an official club product. Club names are plain factual text; no club marks or photography are bundled.

- [FIFA: Brazil title campaigns](https://www.fifa.com/es/articles/brasil-copas-mundiales-cantidad-gano-plantel-entrenador-partidos-goleadores) — national-team history, final opponents and players.
- [FIFA: Pelé tribute](https://www.fifa.com/en/articles/a-tribute-to-pele-brazil-santos-new-york-cosmos-legend-fifa-world-cup) — Pelé and historical players.
- [CBF: historic national champions](https://www.cbf.com.br/a-cbf/por-dentro-da-cbf/juridico/a/cbf-oficializa-campeoes-brasileiros-de-1959-a-2010) — expressly dated 1959 and 1971 competition questions; no claim that 1971 was the first recognized national championship.
- [Palmeiras: foundation](https://www.palmeiras.com.br/linha-do-tempo/1914-1920-fundacao-do-palestra-italia-e-primeiro-titulo/) — 1914.
- [CBF: Corinthians history](https://www.cbf.com.br/futebol-brasileiro/noticias/detalhes/competicoes-campeonato-brasileiro-serie-a/corinthians-celebra-114-anos-de-historia) — 1910, São Paulo.
- [Palmeiras: rivalry trophies](https://palmeiras.com.br/galeria-de-titulos/) — Derby, Choque-Rei, Clássico da Saudade.
- [Internacional: Gre-Nal archive](https://internacional.com.br/clube/grenais) — Gre-Nal and Porto Alegre.
- [Náutico: club history and honours](https://www.nautico-pe.com.br/index.php/nossas-conquistas) — Clássico dos Clássicos.

## Optional online data

[Open Trivia DB documentation](https://opentdb.com/api_config.php) confirms no key, free access, at most 50 questions per call, one category per call, and one request per IP per five seconds. API response codes 1–5 are handled. Requests use category 21 (sports), multiple choice and base64 encoding. There is no Brazil-only category or localization parameter in the documented API. The app therefore keeps football-related results in a clearly named **English practice pack** with its entire round interface temporarily in English (the chosen app/widget language is preserved), never substitutes them for translated bundled Brazilian content, persists them for offline use, deduplicates by question text and filters other sports and financial topics. It does not claim this is an official or live Brazilian football feed. A batch may contain no eligible questions; that is reported without removing existing content.

API content is credited to Open Trivia DB in-app and on each review card. Its [CC BY-SA 4.0 licence](https://creativecommons.org/licenses/by-sa/4.0/) applies to imported questions and their reordered answer presentation. Original source wording is retained; no machine translations are passed off as provided translations. The app itself is free and contains no advertising or purchases.

## Apple services

- [GameKit](https://developer.apple.com/documentation/gamekit/): optional player authentication, native invitations, two-player turn-based matches, serialized shared question IDs and player scores, local pending-turn retry, outcomes and match quitting.
- [Turn-based matches](https://developer.apple.com/documentation/gamekit/creating-turn-based-games): each player answers the same ten question IDs in one turn; no realtime gameplay claim. Modern event listener callbacks switch to MainActor before touching UI.
- [Leaderboards](https://developer.apple.com/documentation/gamekit/encourage-progress-and-competition-with-leaderboards): season score is the sum of the best round in each of four categories, range 0–5600. Friends scope uses the native leaderboard. Configure a recurring 28-day leaderboard with ID `org.ludoverde.futebolmente.season28`, integer score, high to low, best score. App Store Connect configuration and two real signed-in players are required for end-to-end service verification.
- [Privacy required reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype): UserDefaults reasons 1C8F.1 (same app group) and CA92.1 (private fallback); manifest included in app and extension. No tracking SDK.

## Conflicting requirements resolved

- One shipping app target plus a mandatory WidgetKit extension. The third target is an XCTest runner, not another product app. Five production Swift files, one QA Swift file.
- Live Activities are explicitly excluded by the individual brief: short question rounds do not start an activity; `NSSupportsLiveActivities` is false.
- No verified fixture calendar is supplied by either bundled content or Open Trivia DB. The monthly first-Saturday classics quiz is an **editorial quiz calendar**, labelled as such throughout UI. It does not invent future league matches. Local notifications use the same calendar.
- `remote-notification` and APNs entitlement are present as requested, but no token is requested and no server or realtime push claim exists. Daily/classics reminders and turn reminders after an explicit/foreground Game Center sync are local notifications.
- Background refresh only checks optional English questions after explicit opt-in; scheduling is discretionary to iOS. Offline library, scoring, local duels and widgets require no network or account.

The [App Store Connect recurring leaderboard limits](https://developer.apple.com/help/app-store-connect/configure-game-center/manage-leaderboards/) specify a maximum recurrence of 30 days. The app uses a fixed 28-day knowledge season, epoch **2026-11-02 00:00:00 UTC**, duration and restart interval both **28 days (2,419,200 seconds)**. Local season keys, score retry keys and date labels use the same epoch. Configure the Game Center board to these exact values. This avoids mismatched calendar-month lengths or device time zones.

`Resources/Pacotes.json` contains two curated ten-question event packs, São Paulo classics and Rio & Brazil classics. They rotate by calendar month and use the same editorial first-Saturday reminder schedule. Their round history and score are real local results; event rounds do not contribute to the four-category season cup.

## WinQuiz 1 editorial edition

The offline bank now has 240 cards across 12 tours. The original 48 IDs and answer indices are preserved for saved attempts, event packs and previously shared scorecards. New IDs have the form `wq-<tour>-<question>`. Each card includes an ISO verification date, source publisher, reference URL, era, difficulty and a short explanation. The question, answer choices and explanation are available in en-GB, en-US, ar-SA, zh-Hant and pt-BR. The Arabic screens follow right-to-left layout. Club and player names sometimes retain their official spelling.

The references include [FIFA’s archive of Libertadores finals](https://www.fifa.com/pt/news/articles/copa-libertadores-finais-campeoes), [CONMEBOL’s Copa América technical report](https://cdn.conmebol.com/wp-content/uploads/2025/02/GET_CA_2021_POR.pdf#page=15), [CBF’s Copa do Brasil archive](https://www.cbf.com.br/futebol-brasileiro/noticias/copa-brasil-masculino/a/gremio-iguala-flamengo-como-o-clube-com-mais-finais-de-copa-do-brasil) and [FIFA’s Brazil women’s team history](https://www.fifa.com/en/articles/brazil-womens-team-profile-history). The archive linked from each card is the reference for that fact. The tour index in the app supports lookup by the same ID across languages.

A local duel splits the selected tour’s 20 cards into two untimed turns. For every turn position, the cards have matching editorial difficulty and distinct IDs. A tour badge is awarded after 20 solo answers or completion of both turns of a duel. Accuracy counts completed attempts from the recorded era, including retries. The notebook keeps a question in the missed-question list until it is answered correctly.
