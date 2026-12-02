import Foundation

let rName = "WinQuiz 1"
let rChallengeWirePrefix = "FutebolQuizBR-"
let rQ = "group.com.futebolquizbr.app"
let rU = "futebolmente"
let rCats = ["clubs", "national", "legends", "derbies"]
let rBaseLanguage = "en-US"
let rSystemLanguage = "system"
let rTierLanguages = ["en-US", "en-GB", "en-CA", "fr-CA", "en-AU", "de-DE", "fr-FR", "it-IT",
                      "nl-NL", "ja-JP", "ko-KR", "sv-SE", "da-DK", "nb-NO", "fi-FI"]
let rLangs = rTierLanguages + ["ar-SA", "zh-Hant", "pt-BR", "es"]
let rLanguageNames = [
 "en-US": "English (US)", "en-GB": "English (UK)", "en-CA": "English (Canada)",
 "fr-CA": "Français (Canada)", "en-AU": "English (Australia)", "de-DE": "Deutsch",
 "fr-FR": "Français (France)", "it-IT": "Italiano", "nl-NL": "Nederlands",
 "ja-JP": "日本語", "ko-KR": "한국어", "sv-SE": "Svenska", "da-DK": "Dansk",
 "nb-NO": "Norsk bokmål", "fi-FI": "Suomi", "ar-SA": "العربية",
 "zh-Hant": "繁體中文", "pt-BR": "Português (Brasil)", "es": "Español",
]

func rMatchLanguage(_ tag: String) -> String? {
 let parts = tag.replacingOccurrences(of: "_", with: "-").lowercased().split(separator: "-")
 guard let code = parts.first else { return nil }
 if let exact = rLangs.first(where: { $0.lowercased() == parts.joined(separator: "-") }) { return exact }
 let region = parts.first(where: { $0.count == 2 && $0 != code })
 switch code {
 case "en":
  return ["gb": "en-GB", "ca": "en-CA", "au": "en-AU"][region.map(String.init) ?? ""] ?? rBaseLanguage
 case "fr": return region == "ca" ? "fr-CA" : "fr-FR"
 case "de": return "de-DE"
 case "it": return "it-IT"
 case "nl": return "nl-NL"
 case "ja": return "ja-JP"
 case "ko": return "ko-KR"
 case "sv": return "sv-SE"
 case "da": return "da-DK"
 case "nb", "no": return "nb-NO"
 case "fi": return "fi-FI"
 case "ar": return "ar-SA"
 case "pt": return "pt-BR"
 case "es": return "es"
 case "zh": return parts.contains("hant") || ["tw", "hk", "mo"].contains(region.map(String.init) ?? "") ? "zh-Hant" : nil
 default: return nil
 }
}
func rResolveLanguage(_ preferred: [String]) -> String {
 preferred.lazy.compactMap(rMatchLanguage).first ?? rBaseLanguage
}

func rChallengeSeed(_ raw: String) -> String? {
 let code = raw.trimmingCharacters(in: .whitespacesAndNewlines)
 let current = rName + "-"
 let suffix: Substring
 if code.hasPrefix(rChallengeWirePrefix) {
  suffix = code.dropFirst(rChallengeWirePrefix.count)
 } else if code.hasPrefix(current) {
  suffix = code.dropFirst(current.count)
 } else {
  suffix = code[...]
 }
 guard suffix.count == 8, suffix.allSatisfy(\.isHexDigit) else { return nil }
 return rChallengeWirePrefix.uppercased() + suffix.uppercased()
}
#if DEBUG && targetEnvironment(simulator) && !FOOTBALL_WIDGET
enum ScreenshotScreen: String, CaseIterable {
 case playHub = "play-hub"
 case derbyRadio = "derby-radio"
 case duelQuestion = "duel-question"
 case duelHandoff = "duel-handoff"
 case duelResult = "duel-result"
 case verifiedFact = "verified-fact"

 static let selected: ScreenshotScreen? = {
  let process = ProcessInfo.processInfo
  let arguments = process.arguments
  func value(after flag: String) -> String? {
   guard let position = arguments.firstIndex(of: flag),
         arguments.indices.contains(position + 1) else { return nil }
   return arguments[position + 1]
  }
  if arguments.contains("-ReviewScreen") {
   return value(after: "-ReviewScreen").flatMap(ScreenshotScreen.init(rawValue:))
  }
  guard arguments.contains("-AppStoreScreenshots") || process.environment["APPSTORE_SCREENSHOTS"] == "1"
  else { return nil }
  let rawIndex = value(after: "-AppStoreScreenshotScreen")
   ?? process.environment["APPSTORE_SCREENSHOT_SCREEN"] ?? "0"
  guard let index = Int(rawIndex), allCases.indices.contains(index) else { return nil }
  return allCases[index]
 }()

 static let demoStore: UserDefaults? = {
  guard selected != nil else { return nil }
  let suite = "com.futebolquizbr.app.screenshots.v1"
  guard let store = UserDefaults(suiteName: suite) else {
   preconditionFailure("Could not open screenshot defaults")
  }
  store.removePersistentDomain(forName: suite)
  store.set(rBaseLanguage, forKey: "tongue")
  return store
 }()
}
#endif

func rBox() -> UserDefaults {
 #if DEBUG && targetEnvironment(simulator) && !FOOTBALL_WIDGET
 if let demoStore = ScreenshotScreen.demoStore { return demoStore }
 #endif
 return UserDefaults(suiteName: rQ) ?? .standard
}
func rDay(_ d:Date = .now) -> String { let f=DateFormatter(); f.locale=Locale(identifier:"en_US_POSIX"); f.dateFormat="yyyy-MM-dd"; return f.string(from:d) }
let rEpoch:TimeInterval=1793577600
let rCycle:TimeInterval=2419200
func rMonth(_ d:Date = .now)->String {String(Int(floor((d.timeIntervalSince1970-rEpoch)/rCycle)))}
func rPeriod(_ d:Date = .now)->Date {Date(timeIntervalSince1970:rEpoch+floor((d.timeIntervalSince1970-rEpoch)/rCycle)*rCycle)}
func rSeasonText()->String {let f=DateFormatter();f.locale=Locale(identifier:rLocale());f.timeZone=TimeZone(secondsFromGMT:0);f.dateStyle = .medium;return f.string(from:rPeriod())+" – "+f.string(from:rPeriod().addingTimeInterval(rCycle-1))+" · UTC"}
func rChosenLanguage() -> String? { rBox().string(forKey: "tongue").flatMap(rMatchLanguage) }
func rLocale() -> String {
 #if DEBUG && targetEnvironment(simulator) && !FOOTBALL_WIDGET
 if ScreenshotScreen.selected != nil { return rChosenLanguage() ?? rBaseLanguage }
 #endif
 #if DEBUG
 if let override = ProcessInfo.processInfo.environment["WINQUIZ_QA_LANGUAGE"],
    let language = rMatchLanguage(override) { return language }
 #endif
 return rChosenLanguage() ?? rResolveLanguage(Locale.preferredLanguages)
}
func rNumber(_ number: Int, _ language: String = rLocale()) -> String {
 number.formatted(.number.locale(Locale(identifier: language)))
}
func rPair(_ count: Int, _ total: Int, _ language: String = rLocale()) -> String {
 rNumber(count, language) + " / " + rNumber(total, language)
}
func rTime(_ seconds: Int, _ language: String, compact: Bool = false) -> String {
 let formatter = MeasurementFormatter()
 formatter.locale = Locale(identifier: language)
 formatter.unitOptions = .providedUnit
 formatter.unitStyle = compact ? .short : .long
 return formatter.string(from: Measurement(value: Double(seconds), unit: UnitDuration.seconds))
}
func rVerifiedDate(_ iso: String, _ language: String) -> String {
 let parser = ISO8601DateFormatter()
 guard let date = parser.date(from: iso + "T00:00:00Z") else { return iso }
 let formatter = DateFormatter()
 formatter.locale = Locale(identifier: language)
 formatter.calendar = Calendar(identifier: .gregorian)
 formatter.timeZone = TimeZone(secondsFromGMT: 0)
 formatter.dateStyle = .medium
 return formatter.string(from: date)
}
private let rWords: [String:[String:String]] = {
 guard let u=Bundle.main.url(forResource:"Palavras",withExtension:"json"),let d=try? Data(contentsOf:u),let x=try? JSONDecoder().decode([String:[String:String]].self,from:d) else {return [:]};return x
}()
func rT(_ k:String,_ lang:String = rLocale())->String { rWords[lang]?[k] ?? rWords[rBaseLanguage]?[k] ?? k }
struct rV: Codable, Identifiable, Equatable {
 var id:String; var cat:String; var text:[String:String]; var options:[String:[String]]; var answer:Int; var source:String
 var tour:String? = nil
 var era:String? = nil
 var difficulty:Int? = nil
 var checked:String? = nil
 var sourceURL:URL? = nil
 var explanation:[String:String]? = nil
 func ask(_ l:String = rLocale())->String {text[l] ?? text[rBaseLanguage] ?? text["en"] ?? ""}
 func choices(_ l:String = rLocale())->[String] { options[l] ?? options[rBaseLanguage] ?? options["en"] ?? [] }
}
private let bundledQuestions: [rV] = {
 guard let url = Bundle.main.url(forResource: "Perguntas", withExtension: "json"),
       let data = try? Data(contentsOf: url),
       let questions = try? JSONDecoder().decode([rV].self, from: data) else { return [] }
 return questions
}()
func rLibrary() -> [rV] { bundledQuestions }
private let questionsByID = Dictionary(uniqueKeysWithValues: bundledQuestions.map { ($0.id, $0) })
func rQuestion(_ saved: rV) -> rV { questionsByID[saved.id] ?? saved }

let editorialTours = (1...12).map { "tour\($0)" }
let editorialEras = ["eraOrigins", "eraGolden", "eraExpansion", "eraModern", "eraRecent", "eraClubs"]
func duelQueues(_ questions: [rV]) -> ([rV], [rV])? {
 var random = SystemRandomNumberGenerator()
 return duelQueues(questions, using: &random)
}
func duelQueues(_ questions: [rV], using random: inout some RandomNumberGenerator) -> ([rV], [rV])? {
 guard questions.count == 20, Set(questions.map(\.id)).count == questions.count,
       questions.allSatisfy({ $0.difficulty != nil }) else { return nil }
 var first: [rV] = []
 var second: [rV] = []
 for (_, band) in Dictionary(grouping: questions, by: \.difficulty).sorted(by: { ($0.key ?? 0) < ($1.key ?? 0) }) {
  guard band.count.isMultiple(of: 2) else { return nil }
  let shuffled = band.shuffled(using: &random)
  first += shuffled.prefix(band.count / 2)
  second += shuffled.suffix(band.count / 2)
 }
 let order = first.indices.shuffled(using: &random)
 return (order.map { first[$0] }, order.map { second[$0] })
}
func rDaily(_ d:Date = .now)->rV? {let a=rLibrary(); let n=rDay(d).utf8.reduce(0){($0*31+Int($1)) % 100003}; return a.isEmpty ? nil : a[n % a.count]}
struct rPick:Codable,Equatable { var q:rV; var order:[Int]; var chosen:Int?; var left:Int=0; var resolved=false
 var correct:Bool {resolved && chosen==q.answer}
}
struct rRun:Codable,Identifiable,Equatable {
 var id=UUID().uuidString;var eventName:[String:String]?=nil;var cat:String;var kind:String;var items:[rPick];var at=0;var deadline:Date;var started=Date();var match:String?;var second=false
 var untimed:Bool? = nil
 var companionID:String? = nil
 var isUntimed:Bool { untimed == true }
 init(cat:String,kind:String="solo",questions:[rV],match:String?=nil,untimed:Bool=false) {
  var random = SystemRandomNumberGenerator()
  self.init(cat: cat, kind: kind, questions: questions, match: match, untimed: untimed, using: &random)
 }
 init(cat: String, kind: String, questions: [rV], match: String? = nil, untimed: Bool,
      using random: inout some RandomNumberGenerator) {
  self.cat = cat
  self.kind = kind
  self.match = match
  self.untimed = untimed
  items = questions.map { rPick(q: $0, order: $0.choices("en").indices.shuffled(using: &random)) }
  deadline = Date().addingTimeInterval(20)
 }
 var score:Int {items.reduce(0){$0 + ($1.correct ? 100 + max(0,min(20,$1.left))*2 : 0)}}
 var hits:Int {items.filter(\.correct).count}
 var complete:Bool { !items.isEmpty && at==items.count-1 && items[at].resolved }
 mutating func answer(_ value:Int?,now:Date = .now) {
 guard items.indices.contains(at),!items[at].resolved else {return}
 if isUntimed {
  items[at].chosen = value
  items[at].resolved = true
  return
 }
 let t=max(0,min(20,Int(ceil(deadline.timeIntervalSince(now)))))
 items[at].chosen=t>0 ? value : nil;items[at].left=t;items[at].resolved=true
 }
 mutating func advance(now:Date = .now) {guard at<items.count-1,items[at].resolved else{return};at+=1;deadline=now.addingTimeInterval(20)}
}
struct rPast:Codable,Identifiable {var id:String;var date:Date;var cat:String;var score:Int;var hits:Int;var count:Int;var who:String;var kind:String;var reviewIDs:[String]?=nil;var reviewPicks:[Int]?=nil;var reviewTime:[Int]?=nil;var companionID:String?=nil }
struct rState:Codable {
 var cups:[String:[String:Int]]=[:];var bestEver=0;var history:[rPast]=[];var daily:[String]=[];var active:rRun?;var duo:rRun?;var firstScore:Int?;var secondScore:Int?;var pending:[String:Int]=[:];var submitted:[String]=[]
 var completedTours:Set<String>? = nil
 var accuracyByEra:[String:EraAccuracy]? = nil
 var mistakes:Set<String>? = nil
 var streak:Int { var n=0;var d=Date();let c=Calendar.current
 if !daily.contains(rDay(d)) {d=c.date(byAdding:.day,value:-1,to:d) ?? d}
 while daily.contains(rDay(d)) {n+=1;d=c.date(byAdding:.day,value:-1,to:d) ?? d;if n>10000 {break}};return n }
 var best:Int {max(bestEver,history.filter{$0.count==10}.map(\.score).max() ?? 0)}
 func cup(_ cat:String)->Int {cups[rMonth()]?[cat] ?? 0}
 var season:Int {rCats.reduce(0){$0+cup($1)}}
 mutating func record(_ x:rRun) {guard !history.contains(where:{$0.id==x.id}) else{return}
 history.insert(rPast(id:x.id,date:.now,cat:x.cat,score:x.score,hits:x.hits,count:x.items.count,who:x.kind=="local" ? (x.second ? "player2":"player1") : "",kind:x.kind,reviewIDs:x.items.map{$0.q.id},reviewPicks:x.items.map{$0.chosen ?? -1},reviewTime:x.items.map(\.left),companionID:x.companionID),at:0)
 if x.complete {
  if x.kind == "tour" || x.kind == "local" && x.second && x.companionID != nil {
   completedTours = (completedTours ?? []).union([x.cat])
  }
  for pick in x.items { track(rQuestion(pick.q), correct: pick.correct) }
 }
 if x.items.count==10 {bestEver=max(bestEver,x.score)}
 if x.kind=="solo",rCats.contains(x.cat){var m=cups[rMonth()] ?? [:];m[x.cat]=max(m[x.cat] ?? 0,x.score);cups[rMonth()]=m}
 history=Array(history.prefix(300))
 if x.kind=="daily",!daily.contains(rDay(x.started)) {daily.append(rDay(x.started))}
 }
 mutating func restoreEditorialHistory() {
  guard accuracyByEra == nil, !history.isEmpty else { return }
  accuracyByEra = [:]
  for round in history.reversed() {
   for (id, answer) in zip(round.reviewIDs ?? [], round.reviewPicks ?? []) {
    if let question = questionsByID[id] { track(question, correct: answer == question.answer) }
   }
  }
 }

 private mutating func track(_ question: rV, correct: Bool) {
  guard let era = question.era else { return }
  var stats = accuracyByEra?[era] ?? EraAccuracy()
  stats.attempts += 1
  if correct {
   stats.correct += 1
   mistakes?.remove(question.id)
  } else {
   mistakes = (mistakes ?? []).union([question.id])
  }
  if accuracyByEra == nil { accuracyByEra = [:] }
  accuracyByEra?[era] = stats
 }

}
struct EraAccuracy: Codable {
 var attempts = 0
 var correct = 0
}
struct rWire:Codable {var version=1;var ids:[String];var scores:[String:Int]=[:]}
struct rPeek:Codable {
 var completedTours:Set<String>? = nil
 var accuracyByEra:[String:EraAccuracy]? = nil
 var mistakes:Set<String>? = nil
 var streak:Int;var season:Int;var best:Int;var friends:Int;var locale:String;var period:String=rMonth();var day:String=""
 func at(_ date:Date)->rPeek {var p=self;if p.period != rMonth(date){p.season=0;p.period=rMonth(date)};let previous=Calendar.current.date(byAdding:.day,value:-1,to:date) ?? date;if p.day != rDay(date) && p.day != rDay(previous){p.streak=0};return p}
}

func rDate(_ d:Date,_ time:Bool=false)->String {let f=DateFormatter();f.locale=Locale(identifier:rLocale());f.dateStyle = .medium;f.timeStyle=time ? .short:.none;return f.string(from:d)}

struct rPack:Codable {var id:String;var name:[String:String];var ids:[String]}
private let eventPacks: [rPack] = {
 guard let url = Bundle.main.url(forResource: "Pacotes", withExtension: "json"),
       let data = try? Data(contentsOf: url),
       let packs = try? JSONDecoder().decode([rPack].self, from: data) else { return [] }
 return packs
}()
func rEvent() -> rPack? {
 guard !eventPacks.isEmpty else { return nil }
 return eventPacks[(Calendar.current.component(.month, from: Date()) - 1) % eventPacks.count]
}
func rEventName(_ names: [String: String], _ language: String) -> String? {
 let current = eventPacks.first { $0.name["en"] == names["en"] }?.name ?? names
 return current[language] ?? current[rBaseLanguage] ?? current["en"]
}
