import XCTest

final class qVerde:XCTestCase {
 let app=XCUIApplication()
 func shot(_ title:String){let a=XCTAttachment(screenshot:app.screenshot());a.name=title;a.lifetime = .keepAlways;add(a)}
 func launch(_ language: String = "en-US", intro: Bool = false, fresh: Bool = false, system: Bool = false) {
  app.launchEnvironment["WINQUIZ_QA_LANGUAGE"] = system ? "" : language
  app.launchEnvironment["WINQUIZ_QA_SILENT"] = "1"
  app.launchEnvironment["WINQUIZ_QA_SKIP_INTRO"] = intro ? "0" : "1"
  app.launchEnvironment["WINQUIZ_QA_FRESH"] = fresh ? "1" : "0"
  app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language.replacingOccurrences(of: "-", with: "_")]
  app.launch()
 }
 func hit(_ id:String) {let b=app.buttons[id];if !b.waitForExistence(timeout:5) {for _ in 0..<4 {app.swipeUp();if b.exists{break}}};XCTAssertTrue(b.exists,id);for _ in 0..<4 {if b.isHittable{break};if !b.frame.isEmpty && b.frame.midY<app.frame.minY+110 {app.swipeDown()}else {app.swipeUp()}};b.tap()}

 func ten() {
  for _ in 0..<10 { hit("answer-0"); hit("next") }
  XCTAssertTrue(app.buttons["handoff"].exists || app.staticTexts["duel-outcome"].exists
                || app.staticTexts["Round complete"].exists)
 }
 func testHomeUSWithDailyResult() throws {
  continueAfterFailure = false
  launch("en-US", intro: true, fresh: true, system: true)
  hit("intro-skip")
  hit("daily-start")
  let prompt = app.staticTexts["question-text"]
  XCTAssertTrue(prompt.waitForExistence(timeout: 5))
  let questionURL = try XCTUnwrap(Bundle(for: qVerde.self).url(forResource: "Perguntas", withExtension: "json"))
  let cards = try JSONDecoder().decode([rV].self, from: Data(contentsOf: questionURL))
  let visibleQuestion = prompt.label
  let card = try XCTUnwrap(cards.first { $0.ask("en-US") == visibleQuestion })
  let answer = card.choices("en-US")[card.answer]
  let option = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "answer-", answer)).firstMatch
  XCTAssertTrue(option.exists)
  option.tap()
  hit("next")
  XCTAssertTrue(app.staticTexts["Round complete"].waitForExistence(timeout: 5))
  XCTAssertGreaterThan(Int(app.staticTexts["result-score"].label) ?? 0, 0)
  hit("result-done")
  XCTAssertEqual(app.staticTexts["home-brand"].label, "WinQuiz 1")
  XCTAssertTrue(app.staticTexts["Know the game."].exists)
  let daily = app.buttons["daily-start"]
  XCTAssertTrue(app.staticTexts["Completed today"].exists || (daily.exists && daily.label.contains("Completed today")))
  shot("home-en-US-live")
 }
 func testHomeNavigationAndSoundSetting() {
  continueAfterFailure = false
  launch("en-US", fresh: true, system: true)
  hit("home-duel")
  XCTAssertTrue(app.buttons["local-start"].waitForExistence(timeout: 5))
  app.tabBars.buttons["Play"].firstMatch.tap()
  XCTAssertTrue(app.staticTexts["home-brand"].waitForExistence(timeout: 5))
  XCTAssertTrue(app.buttons["tours"].exists)
  XCTAssertTrue(app.buttons["notebook"].exists)
  app.tabBars.buttons["Settings"].firstMatch.tap()
  let sound = app.switches["radio-sound"]
  XCTAssertTrue(sound.waitForExistence(timeout: 5))
  sound.tap()
  if sound.value as? String != "0" {
   sound.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
  }
  XCTAssertEqual(sound.value as? String, "0")
  app.terminate()
  launch("en-US", system: true)
  app.tabBars.buttons["Settings"].firstMatch.tap()
  XCTAssertTrue(sound.waitForExistence(timeout: 5))
  XCTAssertEqual(sound.value as? String, "0")
  sound.tap()
 }
 func test00OnboardingCarousel() {
  continueAfterFailure = false
  print("WINQUIZ_FIRST_LAUNCH \(Date().timeIntervalSince1970)")
  launch("en-US", intro: true, fresh: true, system: true)
  let first = app.staticTexts["intro-page-1"]
  let second = app.staticTexts["intro-page-2"]
  let third = app.staticTexts["intro-page-3"]
  XCTAssertTrue(first.waitForExistence(timeout: 8))
  XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "intro-brand").firstMatch.label, "WinQuiz 1")
  hit("intro-skip")
  XCTAssertEqual(app.staticTexts["home-brand"].label, "WinQuiz 1")
  shot("onboarding-00-after-skip")
  XCTAssertTrue(app.staticTexts["Know the game."].exists || app.buttons["tours"].exists)
  app.terminate()
  launch("en-US", intro: true, system: true)
  XCTAssertFalse(first.exists)
  XCTAssertTrue(app.buttons["tours"].exists)
  app.terminate()
  launch("en-US", intro: true, fresh: true, system: true)
  XCTAssertTrue(first.waitForExistence(timeout: 5))
  shot("onboarding-01-ticket")
  let left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.21, dy: 0.34))
  let right = app.coordinate(withNormalizedOffset: CGVector(dx: 0.77, dy: 0.34))
  print("WINQUIZ_MORPH_START \(Date().timeIntervalSince1970)")
  right.press(forDuration: 0.2, thenDragTo: left, withVelocity: .slow, thenHoldForDuration: 0.15)
  XCTAssertTrue(second.waitForExistence(timeout: 5))
  shot("onboarding-02-sides")
  // Stop partway, hold the changing ticket, and then let it return to page 2.
  let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.21 + min(0.13, 69 / app.frame.width), dy: 0.34))
  left.press(forDuration: 0.20, thenDragTo: middle, withVelocity: .slow, thenHoldForDuration: 0.5)
  XCTAssertTrue(second.exists)
  print("WINQUIZ_REVERSE_START \(Date().timeIntervalSince1970)")
  left.press(forDuration: 0.20, thenDragTo: right, withVelocity: .slow, thenHoldForDuration: 0.15)
  print("WINQUIZ_REVERSE_END \(Date().timeIntervalSince1970)")
  XCTAssertTrue(first.waitForExistence(timeout: 5))
  hit("intro-next")
  XCTAssertTrue(second.exists)
  right.press(forDuration: 0.20, thenDragTo: left, withVelocity: .slow, thenHoldForDuration: 0.15)
  XCTAssertTrue(third.waitForExistence(timeout: 5))
  shot("onboarding-03-question")
  print("WINQUIZ_MORPH_END \(Date().timeIntervalSince1970)")
  hit("intro-back")
  XCTAssertTrue(second.exists)
  hit("intro-next")
  hit("intro-next")
  XCTAssertTrue(app.staticTexts["question-text"].waitForExistence(timeout: 8))
  shot("onboarding-04-real-duel")
  app.terminate()
  launch("en-US", intro: true, system: true)
  XCTAssertFalse(first.exists)
  XCTAssertTrue(app.buttons["resume"].exists)
  XCTAssertEqual(app.staticTexts["home-brand"].label, "WinQuiz 1")
  app.terminate()
 }
 func test01RulesAndContent() throws {
  XCTAssertEqual(Array(rName.utf8), [87, 105, 110, 81, 117, 105, 122, 32, 49])
  XCTAssertEqual(rChallengeSeed("ABCdef12"), "FUTEBOLQUIZBR-ABCDEF12")
  XCTAssertEqual(rChallengeSeed("FutebolQuizBR-ABCDEF12"), rChallengeSeed("WinQuiz 1-ABCDEF12"))
  XCTAssertNil(rChallengeSeed("WinQuiz 1-ABCDEF1Z"))
  for language in rLangs {
   XCTAssertEqual(rResolveLanguage([language]), language)
  }
  for (tag, result) in [("en", "en-US"), ("en_CA", "en-CA"), ("en-AU", "en-AU"), ("fr", "fr-FR"), ("fr_CA", "fr-CA"), ("de-AT", "de-DE"), ("it-CH", "it-IT"), ("ja", "ja-JP"), ("no", "nb-NO"), ("zh-TW", "zh-Hant"), ("zh-Hans", "en-US"), ("ru-RU", "en-US")] {
   XCTAssertEqual(rResolveLanguage([tag]), result)
  }
  XCTAssertEqual(rResolveLanguage([]), "en-US")
  XCTAssertEqual(rResolveLanguage(["ru-RU", "ja-JP"]), "ja-JP")
  XCTAssertNotEqual(rVerifiedDate("2026-12-02", "en-US"), rVerifiedDate("2026-12-02", "en-GB"))
  XCTAssertNotEqual(rNumber(1234, "en-US"), rNumber(1234, "de-DE"))
  XCTAssertEqual(rTime(1, "en-US"), "1 second")
  let b=Bundle(for:qVerde.self)
  let u=try XCTUnwrap(b.url(forResource:"Perguntas",withExtension:"json"));let q=try JSONDecoder().decode([rV].self,from:Data(contentsOf:u));XCTAssertEqual(q.count,240);XCTAssertEqual(Set(q.map(\.id)).count,240)
  for cat in rCats {XCTAssertGreaterThanOrEqual(q.filter{$0.cat==cat}.count,10)}
  let required = rLangs
  for card in q {
   XCTAssertEqual(card.checked, "2026-12-02", card.id)
   XCTAssertEqual(card.sourceURL?.scheme, "https", card.id)
   XCTAssertTrue(editorialEras.contains(card.era ?? ""), card.id)
   for locale in required {
    XCTAssertFalse(card.text[locale, default: ""].isEmpty, "\(card.id) \(locale)")
    XCTAssertEqual(card.options[locale]?.count, 4)
    XCTAssertFalse(card.explanation?[locale, default: ""].isEmpty ?? true)
   }
  }
  for tour in editorialTours {
   let questions = q.filter { $0.tour == tour }
   let (first, second) = try XCTUnwrap(duelQueues(questions))
   XCTAssertEqual(first.count, 10)
   XCTAssertEqual(second.count, 10)
   XCTAssertEqual(first.map(\.difficulty), second.map(\.difficulty))
   XCTAssertTrue(Set(first.map(\.id)).isDisjoint(with: second.map(\.id)))
  }
  for x in q {for l in rLangs {XCTAssertFalse(x.ask(l).isEmpty);XCTAssertEqual(x.choices(l).count,4);XCTAssertEqual(Set(x.choices(l)).count,4);XCTAssertTrue(x.choices(l).indices.contains(x.answer))}}
  var round=rRun(cat:"clubs",questions:Array(q.prefix(10)));let now=Date();round.deadline=now.addingTimeInterval(12)
  round.answer(round.items[0].q.answer,now:now);XCTAssertEqual(round.score,124);round.answer(3,now:now);XCTAssertEqual(round.score,124)
  round.advance(now:now);round.deadline=now.addingTimeInterval(-1);round.answer(round.items[1].q.answer,now:now);XCTAssertNil(round.items[1].chosen);XCTAssertEqual(round.score,124)
  let data=try JSONEncoder().encode(round);let restored=try JSONDecoder().decode(rRun.self,from:data);XCTAssertEqual(restored,round)
  var state=rState();state.record(round);state.record(round);XCTAssertEqual(state.history.count,1)
  state.daily=[rDay(),rDay(Calendar.current.date(byAdding:.day,value:-1,to:Date())!)];XCTAssertEqual(state.streak,2)
  var perfect=rRun(cat:"clubs",questions:Array(q.filter{$0.cat=="clubs"}.prefix(10)))
  for i in 0..<10 {perfect.deadline=now.addingTimeInterval(20);perfect.answer(perfect.items[i].q.answer,now:now);if i<9 {perfect.advance(now:now)}}
  XCTAssertTrue(perfect.complete);XCTAssertEqual(perfect.score,1400);XCTAssertEqual(perfect.hits,10)
  var cup=rState();cup.record(perfect);XCTAssertEqual(cup.season,1400);cup.record(perfect);XCTAssertEqual(cup.history.count,1)
  for _ in 0..<305 {var low=perfect;low.id=UUID().uuidString;for i in low.items.indices {low.items[i].chosen=nil};cup.record(low)}
  XCTAssertEqual(cup.history.count,300);XCTAssertEqual(cup.best,1400);XCTAssertEqual(cup.season,1400)
  cup.daily=[rDay(Calendar.current.date(byAdding:.day,value:-3,to:Date())!)];XCTAssertEqual(cup.streak,0)
  let wire=rWire(ids:perfect.items.map{$0.q.id},scores:["local":1400]);let copy=try JSONDecoder().decode(rWire.self,from:JSONEncoder().encode(wire));XCTAssertEqual(copy.ids.count,10);XCTAssertEqual(copy.scores["local"],1400)
  XCTAssertEqual(rMonth(Date(timeIntervalSince1970:rEpoch)),"0");XCTAssertEqual(rMonth(Date(timeIntervalSince1970:rEpoch-1)),"-1");XCTAssertEqual(rMonth(Date(timeIntervalSince1970:rEpoch+rCycle)),"1")
  let peek=rPeek(streak:3,season:1400,best:1400,friends:0,locale:"en",period:rMonth(),day:rDay())
  XCTAssertEqual(peek.at(Date()).streak,3);XCTAssertEqual(peek.at(Calendar.current.date(byAdding:.day,value:3,to:Date())!).streak,0)
  XCTAssertEqual(peek.at(rPeriod().addingTimeInterval(rCycle)).season,0)
  let packURL=try XCTUnwrap(b.url(forResource:"Pacotes",withExtension:"json"));let packs=try JSONDecoder().decode([rPack].self,from:Data(contentsOf:packURL));XCTAssertEqual(packs.count,2)
  for pack in packs {XCTAssertEqual(Set(pack.ids).count,10);XCTAssertTrue(pack.ids.allSatisfy{id in q.contains{$0.id==id}});XCTAssertTrue(Set(rLangs).isSubset(of: pack.name.keys))}
  let v=try XCTUnwrap(b.url(forResource:"Palavras",withExtension:"json"));let words=try JSONDecoder().decode([String:[String:String]].self,from:Data(contentsOf:v));for l in rLangs {XCTAssertEqual(Set(words[l]!.keys),Set(words["en"]!.keys));XCTAssertTrue(words[l]!.values.allSatisfy{!$0.isEmpty})}
 }
 func test05EditorialDuelStateAndProgress() throws {
  let bundle = Bundle(for: qVerde.self)
  let url = try XCTUnwrap(bundle.url(forResource: "Perguntas", withExtension: "json"))
  let bank = try JSONDecoder().decode([rV].self, from: Data(contentsOf: url))
  let (firstQueue, secondQueue) = try XCTUnwrap(duelQueues(bank.filter { $0.tour == "tour1" }))
  var first = rRun(cat: "tour1", kind: "local", questions: firstQueue, untimed: true)
  var second = rRun(cat: "tour1", kind: "local", questions: secondQueue, untimed: true)
  first.companionID = second.id
  second.companionID = first.id
  second.second = true
  let farFuture = Date().addingTimeInterval(3600)
  first.answer(first.items[0].q.answer, now: farFuture)
  first.advance(now: farFuture)
  var state = rState()
  state.active = first
  state.duo = second
  func roundTrip(_ state: rState) throws -> rState {
   try JSONDecoder().decode(rState.self, from: JSONEncoder().encode(state))
  }
  state = try roundTrip(state)
  XCTAssertEqual(state.active, first)
  XCTAssertEqual(state.active?.score, 100)
  XCTAssertEqual(state.duo, second)
  for index in 1..<10 {
   first.answer(index == 1 ? nil : first.items[index].q.answer)
   first.advance()
  }
  state.record(first)
  state.firstScore = first.score
  let missed = first.items[1].q
  XCTAssertTrue(state.mistakes?.contains(missed.id) == true)
  XCTAssertNil(state.completedTours)
  for index in 0..<10 { second.answer(second.items[index].q.answer); second.advance() }
  state.record(second)
  state.secondScore = second.score
  state.active = second
  state = try roundTrip(state)
  XCTAssertEqual(state.firstScore, 900)
  XCTAssertEqual(state.secondScore, 1000)
  XCTAssertEqual(state.history.map(\.who), ["player2", "player1"])
  XCTAssertEqual(state.history.first?.companionID, first.id)
  XCTAssertEqual(state.accuracyByEra?.values.reduce(0) { $0 + $1.attempts }, 20)
  XCTAssertEqual(state.accuracyByEra?.values.reduce(0) { $0 + $1.correct }, 19)
  XCTAssertEqual(state.completedTours, ["tour1"])
  var retry = rRun(cat: "rematch", kind: "rematch", questions: [missed], untimed: true)
  retry.answer(missed.answer)
  state.record(retry)
  XCTAssertEqual(state.mistakes, [])
  XCTAssertEqual(state.history.count, 3)
  XCTAssertEqual(state.completedTours, ["tour1"])
  var calm = rRun(cat: "tour2", kind: "tour", questions: [firstQueue[0]], untimed: true)
  calm.answer(firstQueue[0].answer, now: farFuture)
  XCTAssertEqual(calm.score, 100)
  state.record(calm)
  XCTAssertEqual(state.completedTours, ["tour1", "tour2"])
 }
 func test06DuelResumesAfterRelaunch() throws {
  continueAfterFailure = false
  let language = "en-US"
  let bundle = Bundle(for: qVerde.self)
  let url = try XCTUnwrap(bundle.url(forResource: "Perguntas", withExtension: "json"))
  let bank = try JSONDecoder().decode([rV].self, from: Data(contentsOf: url))
  launch(language, fresh: true, system: true)
  let tab = app.tabBars.buttons["Duels"]
  if tab.exists { tab.tap() } else { app.buttons["Duels"].firstMatch.tap() }
  shot("radio-01-entry")
  hit("local-start")
  let question = app.staticTexts["question-text"]
  XCTAssertTrue(question.waitForExistence(timeout: 5))
  XCTAssertFalse(app.descendants(matching: .any)["round-timer"].exists)
  let first = question.label
  func respond(correct: Bool) throws {
   let prompt = question.label
   let card = try XCTUnwrap(bank.first { $0.ask(language) == prompt }, prompt)
   let choices = card.choices(language)
   let answer = choices[correct ? card.answer : (card.answer + 1) % choices.count]
   let pick = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "answer-", answer)).firstMatch
   XCTAssertTrue(pick.exists, answer)
   pick.tap()
  }
  try respond(correct: true)
  hit("next")
  let expectedNext = question.label
  let firstScore = app.staticTexts["score-player1"]
  XCTAssertEqual(firstScore.label, "100 points")
  app.terminate()
  launch(language, system: true)
  hit("resume")
  XCTAssertEqual(question.label, expectedNext)
  XCTAssertEqual(firstScore.label, "100 points")
  var firstQuestions = Set([first])
  for i in 1..<10 {
   firstQuestions.insert(question.label)
   if i == 3 { shot("radio-02-question") }
   try respond(correct: i < 8)
   hit("next")
  }
  XCTAssertEqual(firstQuestions.count, 10)
  XCTAssertEqual(app.staticTexts["result-score"].label, "800")
  shot("radio-03-handoff")
  app.terminate()
  launch(language, system: true)
  hit("resume")
  hit("handoff")
  XCTAssertEqual(firstScore.label, "800 points")
  XCTAssertEqual(app.staticTexts["score-player2"].label, "0 points")
  for i in 0..<10 {
   XCTAssertFalse(firstQuestions.contains(question.label))
   if i == 2 { shot("radio-04-second-player") }
   try respond(correct: i < 6)
   hit("next")
  }
  XCTAssertTrue(app.staticTexts["duel-outcome"].exists)
  XCTAssertEqual(app.staticTexts["score-player2"].label, "600 points")
  shot("radio-05-result")
  let review = app.scrollViews.firstMatch
  let nearBottom = review.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.83))
  let nearTop = review.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32))
  nearBottom.press(forDuration: 0.08, thenDragTo: nearTop, withVelocity: .slow, thenHoldForDuration: 0)
  let reviewPlayer = app.descendants(matching: .any)["review-player"].firstMatch
  XCTAssertTrue(reviewPlayer.waitForExistence(timeout: 5))
  shot("radio-06-newspaper")
  nearTop.press(forDuration: 0.08, thenDragTo: nearBottom, withVelocity: .slow, thenHoldForDuration: 0)
  hit("round-rematch")
  XCTAssertFalse(app.descendants(matching: .any)["round-timer"].exists)
  hit("round-leave")
 }
 func test08TimedRadioDial() {
  continueAfterFailure = false
  launch("en-US", fresh: true, system: true)
  let tab = app.tabBars.buttons["Duels"]
  if tab.exists { tab.tap() } else { app.buttons["Duels"].firstMatch.tap() }
  let timed = app.switches["duel-timed"]
  XCTAssertTrue(timed.waitForExistence(timeout: 5))
  timed.tap()
  if String(describing: timed.value ?? 0) != "1" {
   timed.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
  }
  XCTAssertEqual(String(describing: timed.value ?? 0), "1")
  hit("local-start")
  let dial = app.descendants(matching: .any)["round-timer"]
  XCTAssertTrue(dial.waitForExistence(timeout: 6))
  let start = dial.label
  shot("radio-07-timed-dial")
  let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", start), object: dial)
  wait(for: [moved], timeout: 5)
  hit("round-leave")
 }
 func test09SystemLocalesAndScreens() throws {
  continueAfterFailure = false
  let bundle = Bundle(for: qVerde.self)
  let url = try XCTUnwrap(bundle.url(forResource: "Perguntas", withExtension: "json"))
  let bank = try JSONDecoder().decode([rV].self, from: Data(contentsOf: url))
  for (locale, title) in [("de-DE", "Duelle"), ("ja-JP", "対戦")] {
   launch(locale, fresh: true, system: true)
   XCTAssertEqual(app.staticTexts["home-brand"].label, "WinQuiz 1")
   let tab = app.tabBars.buttons[title]
   if tab.exists { tab.tap() } else { app.buttons[title].firstMatch.tap() }
   shot("tier-entry-" + locale)
   hit("local-start")
   let question = app.staticTexts["question-text"]
   XCTAssertTrue(question.waitForExistence(timeout: 5))
   let prompt = question.label
   let card = try XCTUnwrap(bank.first { $0.ask(locale) == prompt }, prompt)
   XCTAssertNotEqual(card.ask(locale), card.ask("en-US"))
   shot("tier-question-" + locale)
   app.terminate()
  }
  launch("ru-RU", fresh: true, system: true)
  XCTAssertTrue(app.staticTexts["Know the game."].waitForExistence(timeout: 5))
  XCTAssertEqual(app.staticTexts["home-brand"].label, "WinQuiz 1")
 }
 func test07QuestionIDInFiveLocales() throws {
  continueAfterFailure = false
  let languages = ["en-GB", "en-US", "ar-SA", "zh-Hant", "pt-BR"]
  let bundle = Bundle(for: qVerde.self)
  let file = try XCTUnwrap(bundle.url(forResource: "Perguntas", withExtension: "json"))
  let bank = try JSONDecoder().decode([rV].self, from: Data(contentsOf: file))
  let expected = try XCTUnwrap(bank.first { $0.id == "wq-01-01" })
  for language in languages {
   launch(language)
   hit("notebook")
   hit("fact-index")
   let search = app.searchFields.firstMatch
   if !search.isHittable { app.swipeDown() }
   XCTAssertTrue(search.waitForExistence(timeout: 5))
   search.tap()
   search.typeText(expected.id)
   hit("fact-row-" + expected.id)
   XCTAssertTrue(app.staticTexts[expected.ask(language)].waitForExistence(timeout: 5), language)
   XCTAssertTrue(app.staticTexts[expected.id].exists)
   XCTAssertTrue(app.staticTexts["fact-verified"].label.contains(rVerifiedDate("2026-12-02", language)))
   shot("winquiz-fact-" + language)
   app.terminate()
  }
 }
 func test02FullProductFlow() throws {
  continueAfterFailure=false;launch("en", fresh: true);XCTAssertTrue(app.staticTexts["Know the game."].waitForExistence(timeout:10));shot("01-home-en")
  hit("cat-clubs");XCTAssertTrue(app.staticTexts["question-text"].waitForExistence(timeout:10));shot("02-round")
  hit("answer-0");shot("03-answer-review");hit("next");hit("round-leave");app.terminate();launch();hit("resume")
  XCTAssertTrue(app.staticTexts["question-text"].exists);let timeout=app.buttons["next"];XCTAssertTrue(timeout.waitForExistence(timeout:24));shot("04-expired-timer");hit("next")
  for _ in 2..<10 {hit("answer-0");hit("next")}
  XCTAssertTrue(app.staticTexts["Round complete"].waitForExistence(timeout:5));shot("05-results");hit("result-done")
  hit("daily-start");hit("answer-0");hit("next");shot("06-daily-result");hit("result-done")
  hit("event-start");shot("06b-classics-pack");ten();hit("result-done")
  app.tabBars.buttons["Standings"].tap();shot("07-standings");app.swipeUp();XCTAssertTrue(app.staticTexts["On this device"].exists)
  app.tabBars.buttons["Duels"].tap();shot("08-duels");hit("local-start");ten();hit("handoff");ten();shot("09-local-duel-result");hit("result-done")
  app.tabBars.buttons["Settings"].tap();shot("10-settings")
  let settingsBrand = app.staticTexts["settings-brand"]
  for _ in 0..<4 where !settingsBrand.isHittable { app.swipeUp() }
  XCTAssertEqual(settingsBrand.label, "WinQuiz 1")
  shot("winquiz-name-settings")
  let widgetLink = app.descendants(matching: .any).matching(identifier: "widget-gallery").firstMatch
  for _ in 0..<4 where !widgetLink.isHittable { app.swipeDown() }
  XCTAssertTrue(widgetLink.isHittable)
  widgetLink.tap()
  XCTAssertTrue(app.descendants(matching:.any)["widget-preview"].waitForExistence(timeout:5));XCTAssertTrue(app.staticTexts["WinQuiz 1"].exists);shot("11-widget-small");app.segmentedControls.buttons["M"].tap();shot("12-widget-medium");app.segmentedControls.buttons["L"].tap();shot("13-widget-large");app.segmentedControls.buttons.element(boundBy:3).tap();shot("14-widget-lock")
 }
 func test03HomeInAllLanguages() throws {
  let b=Bundle(for:qVerde.self);let u=try XCTUnwrap(b.url(forResource:"Palavras",withExtension:"json"));let words=try JSONDecoder().decode([String:[String:String]].self,from:Data(contentsOf:u))
  for l in rLangs {launch(l, system: true);XCTAssertTrue(app.staticTexts[words[l]!["headline"]!].waitForExistence(timeout:10),l);XCTAssertEqual(app.staticTexts["home-brand"].label,"WinQuiz 1",l);shot("locale-"+l);if l=="en-US",app.frame.width>700 {XCUIDevice.shared.orientation = .landscapeLeft;shot("tablet-landscape");XCUIDevice.shared.orientation = .portrait};app.terminate()}
 }
 func test04NotificationDenial() {
  launch();app.tabBars.buttons["Settings"].tap();hit("notifications")
  let deny=app.alerts.buttons["Don’t Allow"];let deny2=app.alerts.buttons["Don't Allow"]
  let native = app.alerts.firstMatch
  let system = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
  let prompt = native.exists ? native : system
  if prompt.exists {
   XCTAssertTrue(prompt.label.contains("WinQuiz 1") || prompt.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "WinQuiz 1")).firstMatch.exists)
  }
  if deny.exists { deny.tap() } else if deny2.exists { deny2.tap() }
  else if prompt.buttons["Don’t Allow"].exists { prompt.buttons["Don’t Allow"].tap() }
  else if prompt.buttons["Don't Allow"].exists { prompt.buttons["Don't Allow"].tap() }
  XCTAssertTrue(app.staticTexts["Notifications are off in system settings. Everything else works offline."].waitForExistence(timeout:10));shot("14-notification-denied")
 }
}
