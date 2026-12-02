import SwiftUI
import Combine
import UserNotifications
import WidgetKit
import AVFoundation
import OSLog

@MainActor final class tZ:ObservableObject {
 @Published var state:rState
 @Published var language=rLocale()
 @Published var languageChoice = rChosenLanguage() ?? rSystemLanguage
 @Published var tab=0
 @Published var open=false
 @Published var radioSound = rBox().object(forKey: "radioSound") as? Bool ?? true {
  didSet {
   rBox().set(radioSound, forKey: "radioSound")
   if !radioSound { speaker.stop() }
  }
 }
 private let speaker = RadioAudio()
 @Published var note=""
 @Published var busy=false
 @Published var imported:[rV]=[]
 @Published var reminders=false
 @Published var denied=false
 let online=nZ()
 static let shared=tZ()
 init() {
  #if DEBUG && targetEnvironment(simulator)
  if let screen = ScreenshotScreen.selected {
   state = rState()
   online.owner = self
   seedScreenshot(screen)
   return
  }
  #endif
  #if DEBUG
  if ProcessInfo.processInfo.environment["WINQUIZ_QA_FRESH"] == "1" {
   rBox().removeObject(forKey: "radioIntroSeen")
   rBox().removeObject(forKey: "estado")
   rBox().removeObject(forKey: "tongue")
   rBox().removeObject(forKey: "radioSound")
   radioSound = true
   languageChoice = rSystemLanguage
   language = rLocale()
  }
  #endif
  state=(rBox().data(forKey:"estado").flatMap{try? JSONDecoder().decode(rState.self,from:$0)}) ?? rState()
  state.restoreEditorialHistory()
  imported=(rBox().data(forKey:"extra").flatMap{try? JSONDecoder().decode([rV].self,from:$0)}) ?? []
  reminders=rBox().bool(forKey:"reminders");online.owner=self
 }
 func save() {
  if let d=try? JSONEncoder().encode(state){rBox().set(d,forKey:"estado")}
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.selected != nil { return }
  #endif
  let p=rPeek(streak:state.streak,season:state.season,best:state.best,friends:0,locale:language,period:rMonth(),day:state.daily.max() ?? "")
  if let d=try? JSONEncoder().encode(p) {rBox().set(d,forKey:"peek")}; WidgetCenter.shared.reloadAllTimelines()
 }
 func lang(_ choice: String) {
  languageChoice = choice
  if choice == rSystemLanguage { rBox().removeObject(forKey: "tongue") }
  else { rBox().set(choice, forKey: "tongue") }
  refreshLanguage()
 }
 func refreshLanguage() {
  let next = rLocale()
  guard next != language else { return }
  language = next
  note = ""
  online.message = ""
  save()
  if reminders { Task { await schedule() } }
 }
 func begin(_ cat:String,kind:String="solo",questions:[rV]?=nil,match:String?=nil) {
  guard state.active==nil else {open=true;return}
  let a=questions ?? Array(rLibrary().filter{$0.cat==cat}.shuffled().prefix(10));guard !a.isEmpty else{return}
  let x=rRun(cat:cat,kind:kind,questions:a,match:match)
  state.active=x;if let match {rBox().set(a.map(\.id),forKey:"match-"+match)};save();open=true
 }
 func startDuel(_ tour: String, calm: Bool = true) {
  var random = SystemRandomNumberGenerator()
  startDuel(tour, calm: calm, using: &random)
 }
 private func startDuel(_ tour: String, calm: Bool, using random: inout some RandomNumberGenerator) {
  guard state.active == nil else { open = true; return }
  guard let (first, second) = duelQueues(rLibrary().filter { $0.tour == tour }, using: &random) else { return }
  var left = rRun(cat: tour, kind: "local", questions: first, untimed: calm, using: &random)
  var right = rRun(cat: tour, kind: "local", questions: second, untimed: calm, using: &random)
  right.second = true
  left.companionID = right.id
  right.companionID = left.id
  state.active = left
  state.duo = right
  state.firstScore = nil
  state.secondScore = nil
  save()
  open = true
  playRadio(.opening)
 }
 #if DEBUG && targetEnvironment(simulator)
 private func seedScreenshot(_ screen: ScreenshotScreen) {
  switch screen {
  case .playHub:
   daily()
   if let pick = state.active?.items.first {
    answer(pick.q.answer)
    next()
    close()
   }
  case .derbyRadio:
   tab = 1
  case .duelQuestion, .duelHandoff, .duelResult:
   tab = 1
   var random = ScreenshotDuelRandom()
   startDuel(editorialTours[0], calm: true, using: &random)
   if screen == .duelQuestion {
    answerScreenshotQuestions(3, correct: 3)
   } else {
    answerScreenshotQuestions(10, correct: 8)
    if screen == .duelResult {
     second()
     answerScreenshotQuestions(10, correct: 6)
    }
   }
  case .verifiedFact:
   break
  }
 }

 private func answerScreenshotQuestions(_ count: Int, correct: Int) {
  for index in 0..<count {
   guard let run = state.active else { return }
   let pick = run.items[run.at]
   let answerIndex: Int? = index < correct ? pick.q.answer : pick.order.first { $0 != pick.q.answer }
   answer(answerIndex)
   next()
  }
 }
 #endif
 func startTour(_ tour: String, calm: Bool) {
  guard state.active == nil else { open = true; return }
  let cards = rLibrary().filter { $0.tour == tour }.shuffled()
  guard cards.count == 20 else { return }
  state.active = rRun(cat: tour, kind: "tour", questions: cards, untimed: calm)
  save()
  open = true
 }
 func rematch(_ ids: Set<String>) {
  let cards = rLibrary().filter { ids.contains($0.id) }.shuffled()
  guard !cards.isEmpty else { return }
  if let active = state.active, !state.history.contains(where: { $0.id == active.id }) {
   open = true
   return
  }
  state.active = rRun(cat: "rematch", kind: "rematch", questions: cards, untimed: true)
  state.duo = nil
  save()
  open = true
 }
 func event() {
  guard let p=rEvent() else{return};let library=rLibrary();let questions=p.ids.compactMap{id in library.first{$0.id==id}}
  guard questions.count==10 else{return};let wasEmpty=state.active==nil;begin("events",kind:"event",questions:questions)
  if wasEmpty {state.active?.eventName=p.name;save()}
 }
 func daily() {guard !state.daily.contains(rDay()),let q=rDaily() else {return};begin("daily",kind:"daily",questions:[q])}
 func answer(_ choice: Int?) {
  guard var run = state.active else { return }
  let wasResolved = run.items[run.at].resolved
  run.answer(choice)
  let pick = run.items[run.at]
  state.active = run
  save()
  if run.kind == "local", open, !wasResolved, pick.resolved, pick.chosen != nil {
   playRadio(pick.correct ? .correct : .incorrect)
  }
 }
 private func playRadio(_ cue: RadioAudio.Cue) {
  guard radioSound else { return }
  speaker.play(cue)
 }
 func tick() {if let x=state.active,!x.isUntimed,!x.items[x.at].resolved,x.deadline<=Date() {answer(nil)}}
 func next() {
  guard var x=state.active else{return}
  if x.complete {finalize();return}; x.advance();state.active=x;save()
 }
 func finalize() {
  guard let x=state.active,x.complete else{return};state.record(x)
  if x.kind=="local" {if x.second {state.secondScore=x.score}else {state.firstScore=x.score}}
    save()
 }
 func second() {
  guard let current = state.active, current.kind == "local", !current.second,
        state.history.contains(where: { $0.id == current.id }), var next = state.duo else { return }
  if next.companionID == nil { next.id = UUID().uuidString }
  next.second = true
  next.started = Date()
  next.deadline = Date().addingTimeInterval(20)
  state.active = next
  save()
  playRadio(.handoff)
 }
 func close() {state.active=nil;state.duo=nil;save();open=false}
 func route(_ u:URL) {switch u.host {case "daily":tab=0;if state.active != nil {open=true}else{daily()};case "category":tab=0;let cat=u.lastPathComponent;if rCats.contains(cat){begin(cat)};case "events":tab=0;event();case "duels":tab=1;case "rank":tab=2;default:tab=0}}
 func erase() {state=rState();imported=[];rBox().removeObject(forKey:"extra");save()}
 func toggleReminders() async {
  #if DEBUG && targetEnvironment(simulator)
  guard ScreenshotScreen.selected == nil else { return }
  #endif
  if reminders {reminders=false;rBox().set(false,forKey:"reminders");UNUserNotificationCenter.current().removeAllPendingNotificationRequests();return}
  do {let ok=try await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound,.badge]);denied = !ok;reminders=ok;rBox().set(ok,forKey:"reminders");if ok {await schedule()}}catch{denied=true}
 }
 func schedule() async {
  let c=UNUserNotificationCenter.current();let s=await c.notificationSettings();guard s.authorizationStatus == .authorized || s.authorizationStatus == .provisional else {denied=true;reminders=false;return}
  c.removePendingNotificationRequests(withIdentifiers:["diaria"]+(0..<12).map{"classicos-\($0)"})
  let sound: UNNotificationSound?
  #if DEBUG
  sound = ProcessInfo.processInfo.environment["WINQUIZ_QA_SILENT"] == "1" ? nil : .default
  #else
  sound = .default
  #endif
  let a=UNMutableNotificationContent();a.title=rT("daily",language);a.body=rT("ready",language);a.sound = sound;a.userInfo=["route":"daily"]
  var d=DateComponents();d.hour=19;d.minute=0
  try? await c.add(UNNotificationRequest(identifier:"diaria",content:a,trigger:UNCalendarNotificationTrigger(dateMatching:d,repeats:true)))
  let calendar=Calendar.current
  for m in 0..<12 {guard let base=calendar.date(byAdding:.month,value:m,to:Date()),let interval=calendar.dateInterval(of:.month,for:base) else{continue}
   let first=calendar.component(.weekday,from:interval.start);let offset=(7-first)%7
   guard let sat=calendar.date(byAdding:.day,value:offset,to:interval.start) else{continue}
   var comp=calendar.dateComponents([.year,.month,.day],from:sat);comp.hour=10;comp.minute=0
   if let next=calendar.date(from:comp),next>Date() {let b=UNMutableNotificationContent();b.title=rT("events",language);b.body=rT("eventTitle",language);b.sound = sound;b.userInfo=["route":"events"];try? await c.add(UNNotificationRequest(identifier:"classicos-\(m)",content:b,trigger:UNCalendarNotificationTrigger(dateMatching:comp,repeats:false)))}
  }
 }
 func remindTurn(_ id:String) async {
  guard reminders,!rBox().bool(forKey:"turn-"+id) else{return};let c=UNMutableNotificationContent();c.title=rT("myTurn");c.body=rT("turnNotice");c.userInfo=["route":"duels"]
  try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:"turn-"+id,content:c,trigger:UNTimeIntervalNotificationTrigger(timeInterval:2,repeats:false)));rBox().set(true,forKey:"turn-"+id)
 }
 func update() async {
  guard !busy else{return};let last=rBox().double(forKey:"downloadAt");guard Date().timeIntervalSince1970-last>=5 else{note=rT("waitUpdate");return};busy=true;defer{busy=false};rBox().set(Date().timeIntervalSince1970,forKey:"downloadAt")
  struct aE:Decodable {var response_code:Int;var results:[aR]}
  struct aR:Decodable {var question:String;var correct_answer:String;var incorrect_answers:[String]}
  func dec(_ s:String)->String {guard let d=Data(base64Encoded:s),let v=String(data:d,encoding:.utf8) else{return s};return v}
  do {
   var req=URLRequest(url:URL(string:"https://opentdb.com/api.php?amount=50&category=21&type=multiple&encode=base64")!);req.timeoutInterval=18
   let (d,r)=try await URLSession.shared.data(for:req);guard (r as? HTTPURLResponse)?.statusCode==200 else{throw URLError(.badServerResponse)}
   let batch=try JSONDecoder().decode(aE.self,from:d);guard batch.response_code==0 else{note=rT(batch.response_code==5 ? "waitUpdate":"noNew");return}
   var count=0
   for a in batch.results {let s=dec(a.question);let text=s.lowercased()
    let football=["soccer","association football","fifa","uefa","premier league","ronaldo","pelé","pele","messi","la liga","bundesliga","brasileirão","copa libertadores"]
    guard football.contains(where:text.contains),!["american football","nfl","rugby","cricket","quidditch","darts","basketball","baseball","hockey","tennis","golf","volleyball","swimming","skiing","cycling","boxing","bet","casino","gambl","odds","jackpot","slot","bonus","wager","cashout","cash-out","lottery","poker","stake","profit","aposta","apostar","salary","money","dollar","wage","million"].contains(where:text.contains) else{continue}
    let choices=([a.correct_answer]+a.incorrect_answers).map(dec);let whole=(s+" "+choices.joined(separator:" ")).lowercased()
    guard !["bet","casino","gambl","odds","jackpot","slot","bonus","wager","cashout","cash-out","lottery","poker","stake","profit","aposta","apostar","salary","money","dollar","wage","million","murder","cocaine","drug","sexual","alcohol","beer"].contains(where:whole.contains),choices.count==4,Set(choices).count==4,!imported.contains(where:{$0.ask("en")==s}) else{continue}
    let id="otdb-"+UUID().uuidString;imported.append(rV(id:id,cat:"extra",text:["en":s],options:["en":choices],answer:0,source:"Open Trivia DB · CC BY-SA 4.0"));count+=1
   }
   imported=Array(imported.suffix(150));rBox().set(try JSONEncoder().encode(imported),forKey:"extra");note=rT(count>0 ? "updated":"noNew")
  }catch{note=rT("networkError")}
 }
}

#if DEBUG && targetEnvironment(simulator)
/// SplitMix64 keeps the shuffled tour and choice order consistent across the three duel captures.
private struct ScreenshotDuelRandom: RandomNumberGenerator {
 private var state: UInt64 = 0

 mutating func next() -> UInt64 {
  state &+= 0x9E3779B97F4A7C15
  var value = state
  value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
  value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
  return value ^ (value >> 31)
 }
}
#endif

/// Short, original cues shaped like a stadium radio ident and a tuning click.
@MainActor private final class RadioAudio {
 enum Cue: String {
  case opening, correct, incorrect, handoff

  struct Note {
   let start: Double
   let length: Double
   let hz: Double
   let gain: Double
  }

  var notes: [Note] {
   switch self {
   case .opening:
    [Note(start: 0.00, length: 0.16, hz: 392, gain: 0.75),
     Note(start: 0.14, length: 0.16, hz: 493.88, gain: 0.75),
     Note(start: 0.29, length: 0.28, hz: 587.33, gain: 0.69),
     Note(start: 0.29, length: 0.26, hz: 392, gain: 0.24)]
   case .correct:
    [Note(start: 0.00, length: 0.13, hz: 493.88, gain: 0.62),
     Note(start: 0.10, length: 0.18, hz: 659.25, gain: 0.64)]
   case .incorrect:
    [Note(start: 0.00, length: 0.10, hz: 349.23, gain: 0.49),
     Note(start: 0.07, length: 0.14, hz: 293.66, gain: 0.44)]
   case .handoff:
    [Note(start: 0.00, length: 0.055, hz: 146.83, gain: 0.55),
     Note(start: 0.055, length: 0.075, hz: 220, gain: 0.55),
     Note(start: 0.12, length: 0.18, hz: 440, gain: 0.50)]
   }
  }
 }

 #if DEBUG
 private let log = Logger(subsystem: "com.futebolquizbr.app", category: "RadioCue")
 #endif
 private var player: AVAudioPlayer?

 func play(_ cue: Cue) {
  #if DEBUG
  let silentQA = ProcessInfo.processInfo.environment["WINQUIZ_QA_SILENT"] == "1"
  #if targetEnvironment(simulator)
  let silent = silentQA || ScreenshotScreen.selected != nil
  #else
  let silent = silentQA
  #endif
  if silent {
   log.notice("WINQUIZ_AUDIO_CUE \(cue.rawValue, privacy: .public)")
   return
  }
  #endif
  do {
   try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
   let next = try AVAudioPlayer(data: wave(cue.notes), fileTypeHint: AVFileType.wav.rawValue)
   next.volume = 0.36
   stop()
   player = next
   next.play()
  } catch {
   stop()
  }
 }

 func stop() { player?.stop() }

 private func wave(_ notes: [Cue.Note]) -> Data {
  let rate = 22_050
  let duration = notes.map { $0.start + $0.length }.max() ?? 0
  let count = Int(ceil(duration * Double(rate)))
  var bytes = Data("RIFF".utf8)
  func append<T: FixedWidthInteger>(_ value: T) {
   var little = value.littleEndian
   withUnsafeBytes(of: &little) { bytes.append(contentsOf: $0) }
  }
  append(UInt32(36 + count * 2))
  bytes.append(contentsOf: "WAVEfmt ".utf8)
  append(UInt32(16))
  append(UInt16(1))
  append(UInt16(1))
  append(UInt32(rate))
  append(UInt32(rate * 2))
  append(UInt16(2))
  append(UInt16(16))
  bytes.append(contentsOf: "data".utf8)
  append(UInt32(count * 2))
  for index in 0..<count {
   let time = Double(index) / Double(rate)
   var mixed = 0.0
   for note in notes {
    let elapsed = time - note.start
    guard elapsed >= 0, elapsed < note.length else { continue }
    let envelope = min(1, elapsed / 0.012, (note.length - elapsed) / 0.046)
    let phase = 2 * Double.pi * note.hz * elapsed
    let tone = 0.79 * sin(phase) + 0.16 * sin(phase * 2) + 0.05 * sin(phase * 3)
    mixed += tone * envelope * note.gain
   }
   append(Int16(clamping: Int(mixed * 19_000)))
  }
  return bytes
 }
}
