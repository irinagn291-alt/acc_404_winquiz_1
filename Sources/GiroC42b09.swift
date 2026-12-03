import SwiftUI
import Combine
@preconcurrency import BackgroundTasks
import UserNotifications
@preconcurrency import GameKit

private let gInk=Color(red:0.039,green:0.165,blue:0.102)
private let gGreen=Color(red:0,green:0.49,blue:0.24)
private let gSun=Color(red:1,green:0.875,blue:0)
private let gPaper=Color(red:0.951,green:0.968,blue:0.940)

final class gDel:NSObject,UIApplicationDelegate,UNUserNotificationCenterDelegate {
 static let refreshID="com.futebolquizbr.app.refresh"
 @MainActor static func plan() {
  #if DEBUG && targetEnvironment(simulator)
  guard ScreenshotScreen.selected == nil else { return }
  #endif
  guard rBox().bool(forKey:"bgUpdates") else {BGTaskScheduler.shared.cancel(taskRequestWithIdentifier:refreshID);return}
  let request=BGAppRefreshTaskRequest(identifier:refreshID);request.earliestBeginDate=Date().addingTimeInterval(3600);try? BGTaskScheduler.shared.submit(request)
 }
 func application(_ application:UIApplication,didFinishLaunchingWithOptions launchOptions:[UIApplication.LaunchOptionsKey:Any]?=nil)->Bool {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.selected != nil {
   UIView.setAnimationsEnabled(false)
   return true
  }
  #endif
  UNUserNotificationCenter.current().delegate=self
  BGTaskScheduler.shared.register(forTaskWithIdentifier:Self.refreshID,using:nil){task in
   let work=Task{@MainActor in
    guard rBox().bool(forKey:"bgUpdates") else{task.setTaskCompleted(success:true);return}
    await tZ.shared.update();Self.plan();task.setTaskCompleted(success:!Task.isCancelled && tZ.shared.note != rT("networkError"))
   };task.expirationHandler={work.cancel()}
  };return true
 }
 func userNotificationCenter(_ center:UNUserNotificationCenter,didReceive response:UNNotificationResponse,withCompletionHandler completionHandler:@escaping()->Void) {let route=response.notification.request.content.userInfo["route"] as? String ?? "daily";Task{@MainActor in tZ.shared.route(URL(string:"\(rU)://\(route)")!)};completionHandler()}
}
@main struct gA:App {
 @UIApplicationDelegateAdaptor(gDel.self) var a
 @StateObject private var z=tZ.shared
 @Environment(\.scenePhase) private var phase
 var body:some Scene {WindowGroup {
     WebLaunchView { link in
         gRoot(z:z).tint(gGreen).environment(\.locale,Locale(identifier:z.language)).environment(\.layoutDirection,z.language == "ar-SA" ? .rightToLeft : .leftToRight).onChange(of: link, initial: true) { _, event in if let event { z.route(event.url) } }.onChange(of:phase){_,p in if p == .background {gDel.plan()};if p == .active {z.refreshLanguage();z.tick()}}
     }
 }}
}
#if DEBUG && targetEnvironment(simulator)
private enum ScreenshotPlayDestination: Hashable {
 case notebook, index, fact

 static let factID = "wq-01-01"
}
#endif

struct gRoot:View {
 @ObservedObject var z:tZ
 @AppStorage("radioIntroSeen", store: rBox()) private var introSeen = false

 #if DEBUG && targetEnvironment(simulator)
 @State private var playPath: [ScreenshotPlayDestination] =
  ScreenshotScreen.selected == .verifiedFact ? [.notebook, .index, .fact] : []
 #endif

 private var needsIntro: Bool {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.selected != nil { return false }
  #endif
  #if DEBUG
  if ProcessInfo.processInfo.environment["WINQUIZ_QA_SKIP_INTRO"] == "1" { return false }
  #endif
  return !introSeen
 }

 @ViewBuilder private var playStack: some View {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.selected == .verifiedFact {
   NavigationStack(path: $playPath) {
    gHome(z: z)
     .navigationDestination(for: ScreenshotPlayDestination.self) { destination in
      switch destination {
      case .notebook:
       gNotebook(z: z)
      case .index:
       gFactIndex(language: z.language, query: ScreenshotPlayDestination.factID)
      case .fact:
       if let question = rLibrary().first(where: { $0.id == ScreenshotPlayDestination.factID }) {
        gFactDetail(question: question, language: z.language)
       }
      }
     }
   }
  } else {
   NavigationStack { gHome(z: z) }
  }
  #else
  NavigationStack { gHome(z: z) }
  #endif
 }

 var body:some View {
  let root = ZStack {
  TabView(selection:$z.tab) {
   playStack.tabItem{Label(rT("home"),systemImage:"soccerball")}.tag(0)
   NavigationStack{gDuels(z:z,n:z.online)}.tabItem{Label(rT("duels"),systemImage:"person.2.fill")}.tag(1)
   NavigationStack{gRank(z:z,n:z.online)}.tabItem{Label(rT("ranking"),systemImage:"chart.bar.xaxis")}.tag(2)
   NavigationStack{gSettings(z:z)}.tabItem{Label(rT("settings"),systemImage:"slider.horizontal.3")}.tag(3)
  }.accessibilityHidden(needsIntro)
  if needsIntro {
   RadioIntro(language: z.language) { play in
    introSeen = true
    if play {
     z.tab = 1
     z.startDuel(editorialTours[0])
    }
   }
  }
  }.fullScreenCover(isPresented:$z.open){gRound(z:z).preferredColorScheme(.light)}
   .preferredColorScheme(needsIntro ? .dark : .light)
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.selected != nil {
   root.defaultAppStorage(rBox()).transaction {
    $0.animation = nil
    $0.disablesAnimations = true
   }
  } else {
   root
  }
  #else
  root
  #endif
 }
}
private struct RadioIntro: View {
 let language: String
 let dismiss: (Bool) -> Void
 @Environment(\.accessibilityReduceMotion) private var reduceMotion
 @Environment(\.layoutDirection) private var direction
 @Environment(\.dynamicTypeSize) private var typeSize
 @State private var page = 0
 @State private var progress = 0.0

 private let headings = ["introTicket", "introSides", "introQuestion"]
 private let descriptions = ["introTicketBody", "introSidesBody", "introQuestionBody"]

 var body: some View {
  GeometryReader { proxy in
   ScrollView {
    let wide = proxy.size.width >= 760 && !typeSize.isAccessibilitySize && proxy.size.height >= 480
    VStack(spacing: 0) {
     HStack {
      Label(rName, systemImage: "antenna.radiowaves.left.and.right")
       .font(.subheadline.monospaced().weight(.heavy))
       .accessibilityLabel(rName).accessibilityIdentifier("intro-brand")
      Spacer(minLength: 10)
      Button(rT("introSkip", language)) { dismiss(false) }
       .font(.subheadline.weight(.bold)).padding(10)
       .accessibilityIdentifier("intro-skip")
     }.padding(.top, 5)
     Spacer(minLength: 12)
     if wide {
      HStack(spacing: 35) {
       artwork(height: min(390, max(230, proxy.size.height - 245)))
        .frame(maxWidth: 580)
       guidance.frame(maxWidth: 395)
      }
     } else {
      artwork(height: min(325, max(180, proxy.size.height * 0.40)))
      guidance.padding(.top, 14)
     }
     Spacer(minLength: 18)
    }.padding(.horizontal, 22)
     .frame(minHeight: proxy.size.height)
     .frame(maxWidth: 1080).frame(maxWidth: .infinity)
     .contentShape(Rectangle())
     .simultaneousGesture(swipe(distance: min(430, proxy.size.width * 0.82)))
   }.scrollBounceBehavior(.basedOnSize)
  }.foregroundStyle(radioPaper).tint(radioGold)
   .background { RadioIntroBackdrop(progress: progress).ignoresSafeArea() }
   .accessibilityElement(children: .contain).accessibilityIdentifier("radio-intro")
   .accessibilityAction(named: Text(rT("next", language))) { if page < 2 { go(page + 1) } }
   .accessibilityAction(named: Text(rT("introBack", language))) { if page > 0 { go(page - 1) } }
 }

 private func artwork(height: CGFloat) -> some View {
  RadioIntroStage(progress: reduceMotion ? Double(page) : progress).frame(height: height)
   .frame(maxWidth: 570).frame(maxWidth: .infinity)
   .accessibilityHidden(true)
 }

 private var guidance: some View {
  VStack(alignment: .leading, spacing: 13) {
   HStack(spacing: 6) {
    ForEach(headings.indices, id: \.self) { i in
     Capsule().fill(i == page ? radioGold : radioPaper.opacity(0.35))
      .frame(width: i == page ? 27 : 8, height: 7)
    }
   }.accessibilityHidden(true)
   Text(rT(headings[page], language))
    .font(.system(.largeTitle, design: .serif).weight(.black))
    .fixedSize(horizontal: false, vertical: true)
    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("intro-page-\(page + 1)")
   Text(rT(descriptions[page], language)).font(.body)
    .fixedSize(horizontal: false, vertical: true)
   Button {
    if page == 2 { dismiss(true) } else { go(page + 1) }
   } label: {
    Label(rT(page == 2 ? "introStart" : "continue", language),
          systemImage: page == 2 ? "mic.fill" : "arrow.forward")
     .font(.headline.weight(.bold)).multilineTextAlignment(.center)
     .padding(12).frame(maxWidth: .infinity, minHeight: 47)
     .foregroundStyle(radioInk).background(radioGold)
   }.buttonStyle(.plain).accessibilityIdentifier("intro-next")
   if page > 0 {
    Button { go(page - 1) } label: {
     Label(rT("introBack", language), systemImage: "chevron.backward")
      .font(.subheadline.weight(.bold)).frame(minHeight: 44)
    }.buttonStyle(.plain).accessibilityIdentifier("intro-back")
   }
  }.frame(maxWidth: .infinity, alignment: .leading)
 }

 private func swipe(distance: CGFloat) -> some Gesture {
  let sign = direction == .rightToLeft ? -1.0 : 1.0
  return DragGesture(minimumDistance: 12, coordinateSpace: .global)
   .onChanged { sample in
    guard !reduceMotion, abs(sample.translation.width) > abs(sample.translation.height) else { return }
    progress = min(2, max(0, Double(page) - sign * sample.translation.width / distance))
   }
   .onEnded { sample in
    let x = sign * sample.translation.width
    let predicted = sign * sample.predictedEndTranslation.width
    guard abs(x) > abs(sample.translation.height) else { go(page); return }
    let intent = abs(x) >= distance * 0.22 ? x : (abs(predicted) >= distance * 0.42 ? predicted : 0)
    go(page + (intent < 0 ? 1 : intent > 0 ? -1 : 0))
   }
 }

 private func go(_ destination: Int) {
  let next = min(2, max(0, destination))
  page = next
  withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.31)) {
   progress = Double(next)
  }
 }
}

private struct RadioIntroBackdrop: View, Animatable {
 var progress: Double
 var animatableData: Double {
  get { progress }
  set { progress = newValue }
 }

 var body: some View {
  let first = min(1, progress)
  let last = max(0, progress - 1)
  let color = Color(red: 0.065 + 0.31 * first - 0.29 * last,
                    green: 0.16 - 0.035 * first + 0.105 * last,
                    blue: 0.13 - 0.045 * first + 0.035 * last)
  Rectangle().fill(color)
 }

}

private struct RadioIntroStage: View, Animatable {
 var progress: Double
 var animatableData: Double {
  get { progress }
  set { progress = newValue }
 }

 var body: some View {
  Canvas { graphics, size in
   var c = graphics
   let unit = min(size.width / 350, size.height / 238)
   c.translateBy(x: (size.width - 350 * unit) / 2, y: (size.height - 238 * unit) / 2)
   c.scaleBy(x: unit, y: unit)
   let split = min(1, progress)
   let open = max(0, progress - 1)
   let highlight = min(1, max(0, (split - 0.38) * 2.2)) * (1 - min(1, open * 2.1))
   let foreground = Color(red: 0.065 + 0.925 * highlight,
                          green: 0.16 + 0.793 * highlight,
                          blue: 0.13 + 0.725 * highlight)

   let motif = CGRect(x: 28, y: 17, width: 295, height: 204)
   c.stroke(Path(roundedRect: motif, cornerRadius: 16), with: .color(radioGold.opacity(0.32)), lineWidth: 1)
   c.stroke(Path(ellipseIn: CGRect(x: 69, y: 13, width: 212, height: 212)),
            with: .color(radioGold.opacity(0.32)), lineWidth: 1)
   var fieldLines = Path()
   fieldLines.addLines([CGPoint(x: 175, y: 17), CGPoint(x: 175, y: 221)])
   fieldLines.addRect(CGRect(x: 28, y: 79, width: 40, height: 78))
   fieldLines.addRect(CGRect(x: 283, y: 79, width: 40, height: 78))
   c.stroke(fieldLines, with: .color(radioGold.opacity(0.32)), lineWidth: 1)

   drawTicket(in: c, center: CGPoint(x: 175 + 34 * split + 28 * open, y: 119 - 30 * split - 7 * open),
              width: 236 - 12 * split, height: 115, angle: -0.07 + 0.28 * split,
              notch: 11, corner: 4, color: radioRust, ink: radioPaper, face: 0, opacity: split)
   drawTicket(in: c, center: CGPoint(x: 175 - 30 * split + 30 * open, y: 119 + 16 * split - 16 * open),
              width: 236 - 16 * split + 42 * open, height: 115 + 10 * split + 43 * open,
              angle: -0.07 - 0.12 * split + 0.19 * open,
              notch: 12 - 2 * split - 10 * open, corner: 4 + 2 * split + 10 * open,
              color: Color(red: 0.98 - 0.78 * split + 0.79 * open,
                           green: 0.78 - 0.22 * split + 0.39 * open,
                           blue: 0.36 - 0.01 * split + 0.50 * open),
              ink: foreground, face: open, opacity: 1)
  }
 }

 private func drawTicket(in graphics: GraphicsContext, center: CGPoint, width: CGFloat, height: CGFloat,
                         angle: Double, notch: CGFloat, corner: CGFloat,
                         color: Color, ink: Color, face: Double, opacity: Double) {
  var c = graphics
  c.opacity = opacity
  c.translateBy(x: center.x, y: center.y)
  c.rotate(by: .radians(angle))
  let rect = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
  let outline = radioTicketOutline(rect, corner: corner, notch: notch)
  var shadow = c
  shadow.translateBy(x: 2, y: 7)
  shadow.fill(outline, with: .color(radioInk.opacity(0.54)))
  c.fill(outline, with: .color(color))
  c.clip(to: outline)

  var rules = Path()
  let division = width * (0.25 + 0.16 * face)
  rules.addLines([CGPoint(x: division, y: rect.minY + 9), CGPoint(x: division, y: rect.maxY - 9)])
  c.stroke(rules, with: .color(ink.opacity(0.55)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
  c.stroke(Path(roundedRect: rect.insetBy(dx: 10, dy: 8), cornerRadius: corner),
           with: .color(ink.opacity(0.38)), lineWidth: 1)

  var ticket = c
  ticket.opacity *= 1 - face
  ticket.draw(Text(Image(systemName: "soccerball")).font(.system(size: 43, weight: .semibold)).foregroundColor(ink),
              at: CGPoint(x: -width * 0.18, y: 0))
  ticket.draw(Text("01").font(.system(size: 32, weight: .black, design: .monospaced)).foregroundColor(ink),
              at: CGPoint(x: width * 0.365, y: 0))

  var question = c
  question.opacity *= face
  question.draw(Text("?").font(.system(size: 70, weight: .black, design: .serif)).foregroundColor(radioRust),
                at: CGPoint(x: rect.minX + 53, y: 4))
  for i in 0..<4 {
   let y = CGFloat(i) * height * 0.16 - height * 0.24
   let dot = CGRect(x: rect.minX + 101, y: y, width: 8, height: 8)
   question.fill(Path(ellipseIn: dot), with: .color(radioGreen))
   question.fill(Path(CGRect(x: dot.maxX + 8, y: y + 3, width: width * 0.31, height: 2)),
                 with: .color(radioInk.opacity(0.5)))
  }
 }
}

struct gHome: View {
 @ObservedObject var z: tZ
 @Environment(\.horizontalSizeClass) private var width
 @Environment(\.dynamicTypeSize) private var typeSize
 private var completedDaily: Bool { z.state.daily.contains(rDay()) }

 var body: some View {
  ScrollView {
   VStack(alignment: .leading, spacing: 22) {
    broadcast
    if width == .regular && !typeSize.isAccessibilitySize {
     HStack(alignment: .top, spacing: 20) {
      dailyCard.frame(maxWidth: .infinity)
      navigationDesk.frame(maxWidth: 350)
     }
    } else {
     dailyCard
     navigationDesk
    }
   VStack(alignment:.leading,spacing:14){Text(rT("categories")).font(.title2.bold());Text(rT("roundInfo")).font(.subheadline).foregroundStyle(.secondary)
    LazyVGrid(columns:typeSize.isAccessibilitySize ? [GridItem(.flexible())]:[GridItem(.flexible()),GridItem(.flexible())],spacing:12){ForEach(Array(rCats.enumerated()),id:\.element){i,k in Button{z.begin(k)}label:{VStack(alignment:.leading,spacing:22){HStack{Image(systemName:["shield.lefthalf.filled","flag.fill","star.fill","person.2.fill"][i]).font(.title2);Spacer();Image(systemName:"arrow.up.right").font(.caption.bold())};Text(rT(k)).font(.headline).fixedSize(horizontal:false,vertical:true)}.foregroundStyle(i==0 ? .white:gInk).frame(maxWidth:.infinity,minHeight:98,alignment:.leading).padding(18).background(i==0 ? gGreen:Color.white,in:RoundedRectangle(cornerRadius:21))}.buttonStyle(.plain).accessibilityIdentifier("cat-"+k)}}
   }
   VStack(alignment:.leading,spacing:12){Label(rT("season"),systemImage:"trophy.fill").font(.headline);HStack(alignment:.firstTextBaseline){Text("\(z.state.season)").font(.system(size:36,weight:.black,design:.rounded)).monospacedDigit();Text("/ " + rNumber(5600) + " " + rT("points")).font(.caption)};Text(rT("seasonInfo")).font(.subheadline);Button(rT("ranking")){z.tab=2}.buttonStyle(.bordered)}.padding(22).frame(maxWidth:.infinity,alignment:.leading).background(gSun.opacity(0.25),in:RoundedRectangle(cornerRadius:24))
   VStack(alignment:.leading,spacing:12){HStack{Image(systemName:"sparkles").foregroundStyle(gGreen);Text(rT("events")).font(.title3.bold())};Text(rEvent()?.name[z.language] ?? rT("eventTitle")).font(.headline);Text(rT("eventInfo")).font(.subheadline);Text(rT("calendarNote")).font(.caption).foregroundStyle(.secondary);Button(rT("start")){z.event()}.buttonStyle(.borderedProminent).accessibilityIdentifier("event-start")}.padding(22).frame(maxWidth:.infinity,alignment:.leading).background(.white,in:RoundedRectangle(cornerRadius:24))

   }.padding(20).frame(maxWidth: 1050).frame(maxWidth: .infinity)
  }.background(radioBase).navigationBarHidden(true)
 }

 private var broadcast: some View {
  VStack(alignment: .leading, spacing: 13) {
   ViewThatFits(in: .horizontal) {
    HStack(spacing: 8) {
     broadcastTitle.frame(minWidth: 160, maxWidth: .infinity, alignment: .leading)
     RadioArtwork().frame(width: width == .regular ? 235 : 116, height: width == .regular ? 160 : 96)
    }
    broadcastTitle
   }
   RadioRule(ruleColor: radioGold.opacity(0.65))
   ViewThatFits(in: .horizontal) {
    HStack(alignment: .top, spacing: 18) { currentRecord }
    VStack(alignment: .leading, spacing: 12) { currentRecord }
   }
   if z.state.active != nil {
    Button { z.open = true } label: { Label(rT("resume"), systemImage: "play.circle.fill") }
     .buttonStyle(RadioAction(color: radioRust)).accessibilityIdentifier("resume")
   } else {
    Button { z.tab = 1 } label: { Label(rT("localDuel"), systemImage: "mic.fill") }
     .buttonStyle(RadioAction(color: radioGreen)).accessibilityIdentifier("home-duel")
   }
  }.padding(18).foregroundStyle(radioPaper).background(radioInk)
 }

 private var broadcastTitle: some View {
  VStack(alignment: .leading, spacing: 6) {
   Text(rName).font(.caption.monospaced().weight(.heavy)).foregroundStyle(radioGold)
    .accessibilityIdentifier("home-brand")
   Text(rT("headline")).font(.system(.largeTitle, design: .serif).weight(.black))
    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
   Text(rT("subhead")).font(.subheadline).fixedSize(horizontal: false, vertical: true)
  }
 }

 @ViewBuilder private var currentRecord: some View {
  score(rT("streak"), value: z.state.streak, icon: "flame.fill")
  score(rT("best"), value: z.state.best, icon: "rosette")
 }

 private func score(_ label: String, value: Int, icon: String) -> some View {
  HStack(spacing: 6) {
   Image(systemName: icon).foregroundStyle(radioGold).accessibilityHidden(true)
   Text(rNumber(value, z.language)).font(.headline.monospacedDigit())
   Text(label).font(.caption)
  }.accessibilityElement(children: .combine)
 }

 private var navigationDesk: some View {
  VStack(spacing: 0) {
   NavigationLink { gTours(z: z) } label: {
    deskRow(rT("tours"), detail: rT("tourCount"), icon: "flag.checkered")
   }.accessibilityIdentifier("tours")
   RadioRule().padding(.horizontal, 12)
   NavigationLink { gNotebook(z: z) } label: {
    deskRow(rT("notebook"), detail: rT("notebookInfo"), icon: "book.closed.fill")
   }.accessibilityIdentifier("notebook")
  }.buttonStyle(.plain)
   .background(radioPaper)
   .overlay { Rectangle().strokeBorder(radioInk.opacity(0.30), lineWidth: 1).allowsHitTesting(false) }
 }

 private func deskRow(_ title: String, detail: String, icon: String) -> some View {
  HStack(alignment: .center, spacing: 12) {
   Image(systemName: icon).foregroundStyle(radioGreen).frame(width: 26).accessibilityHidden(true)
   VStack(alignment: .leading, spacing: 2) {
    Text(title).font(.headline)
    Text(detail).font(.caption).foregroundStyle(radioInk.opacity(0.82))
   }.fixedSize(horizontal: false, vertical: true)
   Spacer(minLength: 3)
   Image(systemName: "chevron.forward").font(.caption.weight(.bold)).accessibilityHidden(true)
  }.foregroundStyle(radioInk).padding(12)
   .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).contentShape(Rectangle())
 }

 private var dailyCard: some View {
  VStack(alignment: .leading, spacing: 10) {
   HStack {
    Label(rT("daily"), systemImage: "sun.max.fill").font(.headline)
    Spacer()
    if completedDaily {
     Image(systemName: "checkmark.seal.fill").foregroundStyle(radioGreen).accessibilityHidden(true)
    }
   }
   RadioRule()
   Text(rDaily()?.ask(z.language) ?? "").font(.system(.title3, design: .serif).weight(.bold))
    .fixedSize(horizontal: false, vertical: true)
   if completedDaily {
    Label(rT("answered"), systemImage: "checkmark").font(.subheadline.weight(.bold))
     .foregroundStyle(radioGreen).accessibilityIdentifier("daily-completed")
   } else {
    Button { z.daily() } label: { Label(rT("tryDaily"), systemImage: "arrow.forward") }
     .buttonStyle(RadioAction()).accessibilityIdentifier("daily-start")
   }
  }.foregroundStyle(radioInk).padding(14).frame(maxWidth: .infinity, alignment: .leading)
   .background(radioPaper)
   .overlay(alignment: .leading) { Rectangle().fill(radioGold).frame(width: 4).accessibilityHidden(true) }
 }
}
struct gDuels: View {
 @ObservedObject var z: tZ
 @ObservedObject var n: nZ
 @State private var tour = editorialTours[0]
 @State private var timed = false
 @Environment(\.horizontalSizeClass) private var width
 @Environment(\.dynamicTypeSize) private var typeSize

 var body: some View {
  ScrollView {
   VStack(alignment: .leading, spacing: 22) {
    if width == .regular && !typeSize.isAccessibilitySize {
     HStack(alignment: .top, spacing: 24) {
      masthead.frame(maxWidth: 430)
      admission.frame(maxWidth: .infinity)
     }
    } else {
     masthead
     admission
    }
    VStack(alignment: .leading, spacing: 12) {
     RadioRule()
     Duel14x4(ids: rLibrary().filter { !$0.id.hasPrefix("wq-") }.map(\.id)) { ids in
      let bank = rLibrary()
      let cards = ids.compactMap { id in bank.first { $0.id == id } }
      if cards.count == 10 { z.begin("duels", kind: "solo", questions: cards) }
     }
    }
   }.padding(.horizontal, 18).padding(.bottom, 30)
    .frame(maxWidth: 1160).frame(maxWidth: .infinity)
  }.background(radioBase)
   .navigationTitle(rT("duels")).navigationBarTitleDisplayMode(.inline)
 }

 private var masthead: some View {
  let expanded = width == .regular || typeSize.isAccessibilitySize
  return VStack(alignment: .leading, spacing: 13) {
   Label(rT("radioDesk"), systemImage: "antenna.radiowaves.left.and.right")
    .font(.caption.monospaced().weight(.bold)).foregroundStyle(radioGold)
   if expanded {
    channelTitle
    RadioArtwork().frame(height: 182).padding(.top, 8)
   } else {
    HStack(spacing: 4) {
     channelTitle.frame(maxWidth: .infinity, alignment: .leading)
     RadioArtwork().frame(width: 115, height: 108)
    }
   }
   RadioRule(ruleColor: radioGold.opacity(0.55))
   Text(rT("localDuel")).font(.subheadline.weight(.semibold))
  }.padding(18).foregroundStyle(radioPaper).frame(maxWidth: .infinity, alignment: .leading)
   .background { Rectangle().fill(radioInk) }
 }

 private var channelTitle: some View {
  Text(rT("radioTitle")).font(.system(.largeTitle, design: .serif).weight(.black))
   .fixedSize(horizontal: false, vertical: true)
   .accessibilityAddTraits(.isHeader)
 }

 private var admission: some View {
  VStack(alignment: .leading, spacing: 13) {
   RadioTicket(tour: tour, stamp: rT("radioAdmission"), accent: radioGreen) {
    Picker(rT("tours"), selection: $tour) {
     ForEach(editorialTours, id: \.self) { Text(rT($0)).tag($0) }
    }.pickerStyle(.menu).tint(radioInk).accessibilityIdentifier("duel-tour")
   }
   RadioScoreboard(language: z.language, first: nil, second: nil, active: nil, showScores: false)
   Toggle(isOn: $timed) {
    Label(rT("timedPlay"), systemImage: "timer").font(.subheadline.weight(.semibold))
   }.tint(radioGreen).accessibilityIdentifier("duel-timed")
   Button { z.startDuel(tour, calm: !timed) } label: {
    Label(z.state.active == nil ? rT("start") : rT("resume"), systemImage: "mic.fill")
   }.buttonStyle(RadioAction(color: radioGreen)).accessibilityIdentifier("local-start")
   Text(rT("radioPlayInfo")).font(.footnote).foregroundStyle(radioInk)
  }
 }
}

private let radioInk = Color(red: 0.065, green: 0.16, blue: 0.13)
private let radioBase = Color(red: 0.91, green: 0.865, blue: 0.76)
private let radioPaper = Color(red: 0.99, green: 0.953, blue: 0.855)
private let radioGreen = Color(red: 0.04, green: 0.35, blue: 0.265)
private let radioRust = Color(red: 0.58, green: 0.19, blue: 0.115)
private let radioGold = Color(red: 0.98, green: 0.78, blue: 0.36)

private struct RadioRule: View {
 var ruleColor = radioInk.opacity(0.45)

 var body: some View {
  Canvas { context, size in
   var line = Path()
   line.move(to: CGPoint(x: 0, y: 1))
   line.addLine(to: CGPoint(x: size.width, y: 1))
   context.stroke(line, with: .color(ruleColor), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
  }.frame(height: 2).accessibilityHidden(true)
 }
}

private struct RadioArtwork: View {
 var body: some View {
  Canvas { graphics, size in
   let u = min(size.width / 230, size.height / 168)
   var c = graphics
   c.translateBy(x: (size.width - 230 * u) / 2, y: (size.height - 168 * u) / 2)
   c.scaleBy(x: u, y: u)
   func plaque(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ color: Color) {
    let path = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
    c.fill(path, with: .color(color))
   }
   func wire(_ points: [CGPoint], _ color: Color, _ weight: Double) {
    var path = Path()
    path.addLines(points)
    c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
   }

   wire([CGPoint(x: 164, y: 58), CGPoint(x: 214, y: 13), CGPoint(x: 224, y: 8)], radioGold, 4)
   wire([CGPoint(x: 44, y: 52), CGPoint(x: 60, y: 32), CGPoint(x: 137, y: 32), CGPoint(x: 155, y: 49)], radioPaper, 6)
   plaque(19, 138, 30, 17, 3, radioGold)
   plaque(176, 138, 30, 17, 3, radioGold)
   plaque(7, 50, 215, 97, 13, radioRust)
   plaque(12, 47, 207, 93, 10, radioPaper)
   plaque(18, 54, 194, 79, 7, radioGold)
   plaque(25, 61, 93, 64, 5, radioInk)
   for row in 0..<7 {
    for column in 0..<12 {
     let hole = CGRect(x: 32 + column * 7, y: 69 + row * 7, width: 3, height: 3)
     c.fill(Path(ellipseIn: hole), with: .color(radioGold.opacity(0.68)))
    }
   }
   plaque(126, 61, 78, 28, 4, radioInk)
   for i in 0..<12 {
    let x = Double(133 + i * 6)
    wire([CGPoint(x: x, y: 71), CGPoint(x: x, y: i.isMultiple(of: 3) ? 82 : 77)], radioGold, 1)
   }
   wire([CGPoint(x: 163, y: 66), CGPoint(x: 163, y: 86)], radioPaper, 2)
   c.fill(Path(ellipseIn: CGRect(x: 171, y: 95, width: 32, height: 32)), with: .color(radioInk))
   c.stroke(Path(ellipseIn: CGRect(x: 176, y: 100, width: 22, height: 22)), with: .color(radioGold), lineWidth: 1)
   wire([CGPoint(x: 187, y: 109), CGPoint(x: 193, y: 102)], radioPaper, 2)
   plaque(130, 102, 27, 4, 2, radioInk)
   plaque(130, 113, 19, 4, 2, radioInk)
  }.accessibilityHidden(true)
 }
}

private struct RadioAction: ButtonStyle {
 var color = radioGreen

 func makeBody(configuration: Configuration) -> some View {
  configuration.label
   .font(.headline.weight(.bold)).multilineTextAlignment(.center)
   .padding(.horizontal, 15).padding(.vertical, 11)
   .frame(maxWidth: .infinity, minHeight: 46)
   .foregroundStyle(radioPaper)
   .background(color.opacity(configuration.isPressed ? 0.78 : 1))
   .overlay(alignment: .bottom) { Rectangle().fill(radioInk.opacity(0.55)).frame(height: 3) }
   .contentShape(Rectangle())
 }
}

private struct RadioTicket<Content: View>: View {
 let tour: String
 let stamp: String
 let accent: Color
 @ViewBuilder var content: Content

 var body: some View {
  let serial = editorialTours.firstIndex(of: tour).map { String(format: "%02d", $0 + 1) } ?? "—"
  VStack(alignment: .leading, spacing: 8) {
   Text(stamp).font(.caption.monospaced().weight(.heavy)).foregroundStyle(accent)
   RadioRule(ruleColor: accent.opacity(0.55))
   HStack(alignment: .center, spacing: 12) {
    Text(serial).font(.system(.largeTitle, design: .monospaced).weight(.black))
     .foregroundStyle(accent).accessibilityLabel(rT("tours") + " " + serial)
    Rectangle().fill(accent.opacity(0.34)).frame(width: 1, height: 33).accessibilityHidden(true)
    content.frame(maxWidth: .infinity, alignment: .leading)
   }
  }.padding(.horizontal, 17).padding(.vertical, 11).foregroundStyle(radioInk)
   .background { RadioPaperShape().fill(radioPaper) }
   .overlay(alignment: .bottomTrailing) { RadioBarCode().padding(.trailing, 13).padding(.bottom, 5) }
 }

 private struct RadioPaperShape: Shape {
  func path(in rect: CGRect) -> Path {
   radioTicketOutline(rect, corner: 2, notch: 7)
  }
 }
}

private func radioTicketOutline(_ rect: CGRect, corner: CGFloat, notch: CGFloat) -> Path {
 let left = rect.minX
 let right = rect.maxX
 let top = rect.minY
 let bottom = rect.maxY
 let middle = rect.midY
 var path = Path()
 path.move(to: CGPoint(x: left + corner, y: top))
 path.addLine(to: CGPoint(x: right - corner, y: top))
 path.addQuadCurve(to: CGPoint(x: right, y: top + corner), control: CGPoint(x: right, y: top))
 path.addLine(to: CGPoint(x: right, y: middle - notch))
 path.addQuadCurve(to: CGPoint(x: right, y: middle + notch), control: CGPoint(x: right - 2 * notch, y: middle))
 path.addLine(to: CGPoint(x: right, y: bottom - corner))
 path.addQuadCurve(to: CGPoint(x: right - corner, y: bottom), control: CGPoint(x: right, y: bottom))
 path.addLine(to: CGPoint(x: left + corner, y: bottom))
 path.addQuadCurve(to: CGPoint(x: left, y: bottom - corner), control: CGPoint(x: left, y: bottom))
 path.addLine(to: CGPoint(x: left, y: middle + notch))
 path.addQuadCurve(to: CGPoint(x: left, y: middle - notch), control: CGPoint(x: left + 2 * notch, y: middle))
 path.addLine(to: CGPoint(x: left, y: top + corner))
 path.addQuadCurve(to: CGPoint(x: left + corner, y: top), control: CGPoint(x: left, y: top))
 path.closeSubpath()
 return path
}

private struct RadioBarCode: View {
 var body: some View {
  Canvas { c, size in
   for (index, weight) in [1, 2, 1, 3, 1, 2, 3, 1, 2, 1, 1, 3].enumerated() {
    c.fill(Path(CGRect(x: Double(index * 3), y: 0, width: Double(weight), height: size.height)),
           with: .color(radioInk.opacity(0.45)))
   }
  }.frame(width: 36, height: 4).accessibilityHidden(true)
 }
}

private struct RadioScoreboard: View {
 let language: String
 let first: Int?
 let second: Int?
 let active: Bool?
 var showScores = true

 var body: some View {
  HStack(spacing: 1) {
   side(key: "player1", value: first, color: radioGreen, onAir: active == false)
   side(key: "player2", value: second, color: radioRust, onAir: active == true)
  }.background(radioInk)
 }

 private func side(key: String, value: Int?, color: Color, onAir: Bool) -> some View {
  VStack(alignment: .leading, spacing: 3) {
   Label(rT(key, language), systemImage: onAir ? "mic.fill" : "person.fill")
    .font(.caption.weight(.heavy)).foregroundStyle(radioPaper)
   if showScores {
    let number = Text(value.map { rNumber($0, language) } ?? "—")
     .font(.system(.title2, design: .monospaced).weight(.heavy))
    let units = Text(" " + rT("points", language)).font(.caption)
    (number + units)
     .accessibilityLabel(value.map { rNumber($0, language) + " " + rT("points", language) } ?? rT("waiting", language))
     .accessibilityIdentifier("score-" + key)
   }
  }.padding(.horizontal, 12).padding(.vertical, 8)
   .frame(maxWidth: .infinity, alignment: .leading)
   .foregroundStyle(radioPaper).background(color)
   .overlay(alignment: .bottom) { Rectangle().fill(onAir ? radioGold : color).frame(height: 3) }
 }
}
struct gRank:View {
 @ObservedObject var z:tZ;@ObservedObject var n:nZ
 var body:some View {ScrollView{LazyVStack(alignment:.leading,spacing:20){
  VStack(alignment:.leading,spacing:12){Label(rT("season"),systemImage:"trophy.fill").font(.title3.bold());Text(rSeasonText()).font(.subheadline);Text(rPair(z.state.season, 5600)).font(.system(size:36,weight:.black,design:.rounded));Text(rT("seasonInfo")).font(.subheadline);ForEach(rCats,id:\.self){k in let best=z.state.cup(k);HStack{Text(rT(k));Spacer();Text(rPair(best, 1400)).monospacedDigit()}.font(.subheadline)}}.padding(24).background(gSun.opacity(0.3),in:RoundedRectangle(cornerRadius:24))
Rankeb456(points:["★":z.state.best],slips:z.state.history.compactMap{row in guard let ids=row.reviewIDs,let picks=row.reviewPicks else{return nil};return Sealeb456.Slip(ids:ids,picks:picks,time:row.reviewTime ?? Array(repeating:0,count:picks.count))},answers:Dictionary(rLibrary().map{($0.id,$0.answer)},uniquingKeysWith:{a,_ in a}))
  Text(rT("localRank")).font(.title2.bold())
  if z.state.history.isEmpty {ContentUnavailableView(rT("emptyRank"),systemImage:"flag.checkered")}
  ForEach(Array(z.state.history.filter{$0.count==10}.sorted{$0.score>$1.score}.prefix(5).enumerated()),id:\.element.id){i,h in HStack{Text(String(format:"%02d",i+1)).font(.title2.bold()).foregroundStyle(gGreen);VStack(alignment:.leading){Text(rT(h.cat)).font(.headline);Text(rDate(h.date)).font(.caption).foregroundStyle(.secondary)};Spacer();Text("\(h.score)").font(.title2.bold()).monospacedDigit()}.padding(18).background(.white,in:RoundedRectangle(cornerRadius:20))}
  if !z.state.history.isEmpty {Text(rT("history")).font(.title2.bold());ForEach(z.state.history){h in NavigationLink { gHistory(row: h, z: z) } label: { HStack{VStack(alignment:.leading){Text(rT(h.cat)).font(.headline);Text(rDate(h.date,true)).font(.caption).foregroundStyle(.secondary);if !h.who.isEmpty {Text(rT(h.who)).font(.caption)}};Spacer();VStack(alignment:.trailing){Text(rPair(h.hits, h.count)).bold();Text(rNumber(h.score) + " " + rT("points")).font(.caption)}}.padding().background(.white,in:RoundedRectangle(cornerRadius:16))}.buttonStyle(.plain)}}
  Text(rT("scoring")).font(.caption).foregroundStyle(.secondary)
 }.padding(20).frame(maxWidth:900).frame(maxWidth:.infinity)}.background(gPaper).navigationTitle(rT("ranking"))}
}
struct gSettings:View {
 @ObservedObject var z:tZ;@State private var erase=false
 var body: some View { Form {
  Section {
   Picker(rT("language"), selection: Binding(get: { z.languageChoice }, set: { z.lang($0) })) {
    Text(rT("systemLanguage")).tag(rSystemLanguage)
    ForEach(rLangs, id: \.self) { language in
     Text(rLanguageNames[language] ?? language).tag(language)
    }
   }.accessibilityIdentifier("language")
  }
  Section { Toggle(rT("radioSound"), isOn: $z.radioSound).accessibilityIdentifier("radio-sound") }
  Section(rT("reminders")){Text(rT("reminderInfo")).font(.subheadline);Button(rT(z.reminders ? "disable":"enable")){Task{await z.toggleReminders()}}.accessibilityIdentifier("notifications");if z.denied{Text(rT("denied")).font(.caption)}}
  Section(rT("updates")){Text(rT("updateInfo")).font(.subheadline);Toggle(rT("background"),isOn:Binding(get:{rBox().bool(forKey:"bgUpdates")},set:{v in rBox().set(v,forKey:"bgUpdates");gDel.plan();z.objectWillChange.send()}));Text(rT("backgroundInfo")).font(.caption);Button{Task{await z.update()}}label:{HStack{Text(rT("download"));if z.busy{Spacer();ProgressView()}}}.disabled(z.busy).accessibilityIdentifier("download");if !z.note.isEmpty{Text(z.note).font(.caption)};if !z.imported.isEmpty{Button(rT("englishPack")+" (\(z.imported.count))"){z.begin("extra",kind:"extra",questions:Array(z.imported.shuffled().prefix(10)))}.accessibilityIdentifier("extra-start")}}
  Section {NavigationLink(rT("widgetTitle")){gGallery().navigationTitle(rT("widgetTitle"))}.accessibilityIdentifier("widget-gallery")}
  Section(rT("sources")){Text(rT("sourceInfo"));Text("FIFA · CBF · Open Trivia DB").font(.caption);Text("Open Trivia DB: CC BY-SA 4.0\nopentdb.com · creativecommons.org/licenses/by-sa/4.0/").font(.caption).textSelection(.enabled);Text(rT("calendarNote"));Text(rT("scoring"))}
  Section(rT("privacy")){Text(rT("privacyInfo")).font(.subheadline);Button(rT("reset"),role:.destructive){erase=true}.accessibilityIdentifier("erase")}
  Section {HStack{Image(systemName:"soccerball").foregroundStyle(gGreen);Text(rName).accessibilityIdentifier("settings-brand");Spacer();Text("1.4.4 (144)").foregroundStyle(.secondary)}.font(.caption)}
 }.navigationTitle(rT("settings")).confirmationDialog(rT("resetConfirm"),isPresented:$erase,titleVisibility:.visible){Button(rT("reset"),role:.destructive){z.erase()};Button(rT("cancel"),role:.cancel){}}}
}
struct gRound:View {
 @ScaledMetric(relativeTo:.title2) private var questionSize:CGFloat=27
 func gL(_ key:String)->String {rT(key,z.language)}
 @ObservedObject var z:tZ
 @Environment(\.horizontalSizeClass) var width
 @Environment(\.dynamicTypeSize) var typeSize
 @Environment(\.accessibilityReduceMotion) private var reduceMotion
 @State private var ticketAngle = 0.0
 @State private var turningTicket = false
 @State private var pulse=Date()
 @State private var reviewingFirst = false
 let clock=Timer.publish(every:0.25,on:.main,in:.common).autoconnect()
 var body:some View {NavigationStack{
  ScrollViewReader { reader in
   ScrollView { if let x = z.state.active {
   LazyVStack(alignment:.leading,spacing:22){
    let finished = z.state.history.contains { $0.id == x.id }
    if x.kind == "local" {
     if finished { duelResult(x) } else { duelQuestion(x) }
    } else if finished { result(x) } else { question(x) }
   }.padding(22).frame(maxWidth:920).frame(maxWidth:.infinity).id("round-top")
   }}.onChange(of: z.state.active?.at) { _, _ in reader.scrollTo("round-top", anchor: .top) }
     .onChange(of: z.state.active?.id) { _, _ in reader.scrollTo("round-top", anchor: .top) }
     .onChange(of: z.state.history.first?.id) { _, _ in reader.scrollTo("round-top", anchor: .top) }
  }.background(z.state.active?.kind == "local" ? radioBase : gPaper).navigationTitle(z.state.active?.eventName.flatMap { rEventName($0, z.language) } ?? gL(z.state.active?.cat ?? "round")).navigationBarTitleDisplayMode(.inline)
  .toolbar{ToolbarItem(placement:.topBarLeading){Button{z.save();z.open=false}label:{Image(systemName:"xmark")}.accessibilityLabel(gL("leave")).accessibilityIdentifier("round-leave").disabled(turningTicket)}}
 }.tint(gGreen).environment(\.locale,Locale(identifier:z.language)).interactiveDismissDisabled().onReceive(clock){d in if z.state.active?.isUntimed == false {pulse=d;z.tick()}}.onAppear{z.tick()}}
 @ViewBuilder func question(_ x:rRun)->some View {
  let pick=x.items[x.at]
  let language = z.language
  let question = rQuestion(pick.q)
  let remains=max(0,Int(ceil(x.deadline.timeIntervalSince(pulse))))
  HStack{Text(gL("question")+" \(x.at+1) / \(x.items.count)").font(.headline);Spacer();if !x.isUntimed {Label("\(remains)",systemImage:"timer").font(.title3.bold()).monospacedDigit().foregroundStyle(remains<6 ? .red:gGreen).accessibilityLabel(rTime(remains, z.language)).accessibilityIdentifier("round-timer")}}
  ProgressView(value:Double(x.at),total:Double(x.items.count)).tint(gGreen)
  Text(question.ask(language)).font(.system(size:width == .regular ? questionSize*1.185:questionSize,weight:.bold,design:.rounded)).fixedSize(horizontal:false,vertical:true).padding(.vertical,12).accessibilityIdentifier("question-text")
  LazyVGrid(columns:width == .regular && !typeSize.isAccessibilitySize ? [GridItem(.flexible()),GridItem(.flexible())]:[GridItem(.flexible())],spacing:12){ForEach(Array(pick.order.enumerated()),id:\.element){i,index in
   Button{z.answer(index)}label:{HStack(spacing:14){Text(["A","B","C","D"][i]).font(.subheadline.bold()).frame(width:34,height:34).background(gPaper,in:Circle());Text(question.choices(language)[index]).font(.headline).multilineTextAlignment(.leading);Spacer();if pick.resolved && index==pick.q.answer {Image(systemName:"checkmark.circle.fill").foregroundStyle(gGreen)}else if pick.resolved && index==pick.chosen {Image(systemName:"xmark.circle.fill").foregroundStyle(.red)}}.foregroundStyle(gInk).padding(18).frame(maxWidth:.infinity,minHeight:72,alignment:.leading).background(pick.resolved && index==pick.q.answer ? gGreen.opacity(0.15):Color.white,in:RoundedRectangle(cornerRadius:20)).overlay{RoundedRectangle(cornerRadius:20).stroke(pick.resolved && index==pick.q.answer ? gGreen:Color.clear,lineWidth:2)}}.buttonStyle(.plain).disabled(pick.resolved).accessibilityIdentifier("answer-\(i)")
  }}
  if pick.resolved {VStack(alignment:.leading,spacing:12){Label(gL(pick.correct ? "correct":(pick.chosen==nil ? "timeout":"incorrect")),systemImage:pick.correct ? "checkmark.circle.fill":"book.fill").font(.headline).foregroundStyle(gGreen);Text(gL("correctAnswer")+": "+question.choices(language)[pick.q.answer]).font(.subheadline);Button(gL(x.complete ? "finish":"next")){z.next()}.buttonStyle(.borderedProminent).controlSize(.large).accessibilityIdentifier("next")}.padding(20).frame(maxWidth:.infinity,alignment:.leading).background(.white,in:RoundedRectangle(cornerRadius:22))}
 }
 @ViewBuilder private func duelQuestion(_ x: rRun) -> some View {
  let accent = x.second ? radioRust : radioGreen
  let pick = x.items[x.at]
  let question = rQuestion(pick.q)
  let choices = question.choices(z.language)
  let remains = max(0, min(20, Int(ceil(x.deadline.timeIntervalSince(pulse)))))
  let showingTime = !x.isUntimed

  VStack(spacing: 0) {
   VStack(alignment: .leading, spacing: 9) {
    RadioTicket(tour: x.cat, stamp: gL("radioQuestionTicket"), accent: accent) {
     VStack(alignment: .leading, spacing: 3) {
      Text(gL(x.cat)).font(.headline.weight(.heavy))
      Text(gL("question") + " \(x.at + 1) / \(x.items.count)").font(.caption.monospaced())
     }
    }
    RadioDial(value: showingTime ? (pick.resolved ? pick.left : remains) : x.at + 1,
              maximum: showingTime ? 20 : x.items.count, timed: showingTime, language: z.language)
   }.padding(11).background(radioInk)

   VStack(alignment: .leading, spacing: 13) {
    Text(question.ask(z.language))
     .font(.system(width == .regular ? .largeTitle : .title2, design: .serif).weight(.bold))
     .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("question-text")
    LazyVGrid(columns: width == .regular && !typeSize.isAccessibilitySize
              ? [GridItem(.flexible(), spacing: 16), GridItem(.flexible())] : [GridItem(.flexible())], spacing: 0) {
     ForEach(Array(pick.order.enumerated()), id: \.element) { index, choice in
      Button { z.answer(choice) } label: {
       let right = pick.resolved && choice == pick.q.answer
       let wrong = pick.resolved && choice == pick.chosen && !right
       HStack(spacing: 11) {
        Text(["A","B","C","D"][index]).font(.system(.subheadline, design: .monospaced).weight(.heavy))
         .foregroundStyle(radioPaper).frame(width: 29, height: 29).background(accent)
         .accessibilityHidden(true)
        Text(choices[choice]).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
         .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        if right || wrong {
         Image(systemName: right ? "checkmark.circle.fill" : "xmark.circle")
          .foregroundStyle(right ? radioGreen : radioRust)
        }
       }.padding(.vertical, 7).frame(minHeight: 44)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { RadioRule(ruleColor: accent.opacity(0.35)) }
      }.buttonStyle(.plain).disabled(pick.resolved).accessibilityIdentifier("answer-\(index)")
     }
    }
    if pick.resolved {
     Label(gL(pick.correct ? "correct" : (pick.chosen == nil ? "timeout" : "incorrect")) + " · " + choices[pick.q.answer],
           systemImage: pick.correct ? "checkmark.seal.fill" : "newspaper")
      .font(.subheadline.weight(.semibold)).foregroundStyle(accent)
     Button { z.next() } label: {
      Label(gL(x.complete ? "finish" : "next"), systemImage: "arrow.right")
     }.buttonStyle(RadioAction(color: accent)).accessibilityIdentifier("next")
    }
   }.padding(16).foregroundStyle(radioInk).background(radioPaper)
  }
  RadioScoreboard(language: z.language,
                  first: x.second ? z.state.firstScore : x.score,
                  second: x.second ? x.score : z.state.secondScore, active: x.second)
 }

 @ViewBuilder private func duelResult(_ x: rRun) -> some View {
  if !x.second {
   VStack(alignment: .leading, spacing: 17) {
    Label(gL("radioHandoff"), systemImage: "arrow.left.arrow.right.circle")
     .font(.system(.title2, design: .serif).weight(.black)).foregroundStyle(radioPaper)
    RadioFlip(angle: ticketAngle, tour: x.cat, language: z.language, score: x.score)
    Text(gL("passDevice")).font(.headline).foregroundStyle(radioPaper)
    Button {
     guard !turningTicket else { return }
     #if DEBUG && targetEnvironment(simulator)
     if ScreenshotScreen.selected != nil { z.second(); return }
     #endif
     if reduceMotion { z.second(); return }
     turningTicket = true
     withAnimation(.easeInOut(duration: 0.6), completionCriteria: .logicallyComplete) {
      ticketAngle = 180
     } completion: {
      if z.state.active?.id == x.id && z.open {
       z.second()
      }
      var reset = Transaction(animation: nil)
      reset.disablesAnimations = true
      withTransaction(reset) { ticketAngle = 0; turningTicket = false }
     }
    } label: {
     Label(gL("handoff"), systemImage: "arrow.left.arrow.right")
    }.buttonStyle(RadioAction(color: radioRust)).disabled(turningTicket).accessibilityIdentifier("handoff")
   }.padding(17).background(radioInk)
  } else {
   let first = z.state.firstScore ?? 0
   let second = z.state.secondScore ?? x.score
   VStack(alignment: .leading, spacing: 11) {
    RadioTicket(tour: x.cat, stamp: gL("radioFinal"), accent: radioGreen) {
     Text(gL("duelResult")).font(.system(.title2, design: .serif).weight(.black))
    }
    RadioScoreboard(language: z.language, first: first, second: second,
                    active: first == second ? nil : second > first)
    Text(first == second ? gL("draw") : gL("winner") + " · " + gL(first > second ? "player1" : "player2"))
     .font(.system(.title3, design: .serif).weight(.black)).foregroundStyle(radioPaper)
     .accessibilityIdentifier("duel-outcome")
   }.padding(12).background(radioInk)
   Button { z.close() } label: {
    Label(gL("done"), systemImage: "checkmark")
   }.buttonStyle(.bordered).accessibilityIdentifier("result-done")
   review(x)
  }
 }

 @ViewBuilder func result(_ x:rRun)->some View {
  VStack(alignment:.leading,spacing:12){Image(systemName:"rosette").font(.system(size:52)).foregroundStyle(gSun);Text(gL("result")).font(.largeTitle.bold());Text("\(x.score)").font(.system(size:60,weight:.black,design:.rounded)).monospacedDigit().accessibilityIdentifier("result-score");Text(rPair(x.hits, x.items.count, z.language) + " · " + gL("correct")).font(.title3)}.foregroundStyle(.white).padding(26).frame(maxWidth:.infinity,alignment:.leading).background(gInk.gradient,in:RoundedRectangle(cornerRadius:26)).accessibilityElement(children:.contain).accessibilityIdentifier("result")
  if x.kind=="online" {Text(gL(z.state.pending[x.match ?? ""]==nil ? "sent":"pending")).font(.subheadline)}
  Button(gL("done")){z.close()}.buttonStyle(.borderedProminent).controlSize(.large).accessibilityIdentifier("result-done")
  review(x)
 }

 @ViewBuilder private func review(_ x: rRun) -> some View {
   let first = z.state.history.first { $0.id == x.companionID }
   let language = z.language
   let missed = Set(x.items.filter { !$0.correct }.map { $0.q.id }).union(first.map { Set(gAttempts($0, library: rLibrary()).filter { $0.chosen != $0.question.answer }.map { $0.question.id }) } ?? [])
   if !missed.isEmpty, x.kind != "extra" {
    Button(gL("rematch")) { reviewingFirst = false; z.rematch(missed) }
     .buttonStyle(.bordered).accessibilityIdentifier("round-rematch")
   }
   RadioPressMasthead(title: gL("review"), language: language)
   if first != nil {
    Picker(gL("review"), selection: $reviewingFirst) {
     Text(gL("player1")).tag(true)
     Text(gL("player2")).tag(false)
    }.pickerStyle(.segmented).accessibilityIdentifier("review-player")
   }
   if reviewingFirst, let first {
    gReview(attempts: gAttempts(first, library: rLibrary()), language: language)
   } else {
    gReview(attempts: x.items.enumerated().map { gAttempt(id: $0.offset, question: $0.element.q, chosen: $0.element.chosen) }, language: language)
   }
 }
}

private struct RadioDial: View {
 let value: Int
 let maximum: Int
 let timed: Bool
 let language: String

 var body: some View {
  VStack(alignment: .leading, spacing: 1) {
   HStack {
    Label(rT(timed ? "radioSeconds" : "radioQuestionDial", language), systemImage: "antenna.radiowaves.left.and.right")
     .font(.caption2.monospaced().weight(.semibold))
    Spacer()
    Text(timed ? rTime(value, language, compact: true) : rNumber(value, language) + " / " + rNumber(maximum, language))
     .font(.system(.footnote, design: .monospaced).weight(.heavy))
   }.foregroundStyle(radioPaper)
   Canvas { graphics, size in
    let inset: CGFloat = 5
    let span = max(0, size.width - 2 * inset)
    var marks = Path()
    marks.move(to: CGPoint(x: inset, y: 12))
    marks.addLine(to: CGPoint(x: size.width - inset, y: 12))
    for index in 0...maximum {
     let x = inset + span * CGFloat(index) / CGFloat(maximum)
     let major = index.isMultiple(of: timed ? 5 : 2)
     marks.move(to: CGPoint(x: x, y: 12))
     marks.addLine(to: CGPoint(x: x, y: major ? 23 : 18))
    }
    graphics.stroke(marks, with: .color(radioGold.opacity(0.85)), lineWidth: 1)
    let x = inset + span * CGFloat(value) / CGFloat(maximum)
    var needle = Path()
    needle.addLines([CGPoint(x: x - 4, y: 2), CGPoint(x: x + 4, y: 2),
                     CGPoint(x: x, y: 9), CGPoint(x: x - 4, y: 2)])
    graphics.fill(needle, with: .color(radioPaper))
    var cursor = Path()
    cursor.addLines([CGPoint(x: x, y: 7), CGPoint(x: x, y: 25)])
    graphics.stroke(cursor, with: .color(radioPaper), lineWidth: 2)
   }.frame(height: 27).accessibilityHidden(true).environment(\.layoutDirection, .leftToRight)
  }.padding(.horizontal, 4)
   .accessibilityElement(children: .ignore)
   .accessibilityLabel(timed ? rTime(value, language)
                             : rT("question", language) + " \(value) / \(maximum)")
   .accessibilityIdentifier(timed ? "round-timer" : "radio-progress")
 }
}

private struct RadioFlip: View, Animatable {
 var angle: Double
 let tour: String
 let language: String
 let score: Int

 var animatableData: Double {
  get { angle }
  set { angle = newValue }
 }

 var body: some View {
  let back = angle >= 90
  RadioTicket(tour: tour, stamp: rT(back ? "radioNextMic" : "radioClosedMic", language),
              accent: back ? radioRust : radioGreen) {
   VStack(alignment: .leading, spacing: 4) {
    Text(rT(back ? "player2" : "player1", language)).font(.system(.title2, design: .serif).weight(.black))
    if back {
     Text(rT("myTurn", language)).font(.subheadline)
    } else {
     Text(rNumber(score, language)).font(.system(.title, design: .monospaced).weight(.heavy))
      .accessibilityIdentifier("result-score")
    }
   }.frame(minHeight: 57, alignment: .leading)
  }.rotation3DEffect(.degrees(back ? angle - 180 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
 }
}

private struct gTours: View {
 @ObservedObject var z: tZ

 var body: some View {
  List(editorialTours, id: \.self) { tour in
   NavigationLink {
    List {
     Section(rT("soloTourInfo")) {
      Button { z.startTour(tour, calm: false) } label: {
       Label(rT("timedPlay"), systemImage: "timer")
      }.accessibilityIdentifier("tour-timed")
      Button { z.startTour(tour, calm: true) } label: {
       Label(rT("calmPlay"), systemImage: "leaf")
      }.accessibilityIdentifier("tour-calm")
     }
     Section {
      Button { z.startDuel(tour) } label: {
       Label(rT("localDuel"), systemImage: "person.2")
      }.accessibilityIdentifier("tour-duel")
     } footer: {
      Text(rT("duelInfo"))
     }
    }.navigationTitle(rT(tour))
   } label: {
    Label(rT(tour), systemImage: z.state.completedTours?.contains(tour) == true ? "rosette" : "flag")
   }.accessibilityIdentifier(tour)
  }.navigationTitle(rT("tours"))
 }
}

private struct gNotebook: View {
 @ObservedObject var z: tZ

 var body: some View {
  List {
   NavigationLink(rT("factIndex")) { gFactIndex(language: z.language) }
    .accessibilityIdentifier("fact-index")
   Section(rT("accuracyMap")) {
    ForEach(editorialEras, id: \.self) { era in
     let stats = z.state.accuracyByEra?[era]
     VStack(alignment: .leading, spacing: 6) {
      HStack {
       Text(rT(era))
       Spacer()
       if let stats {
        Text(Double(stats.correct) / Double(stats.attempts), format: .percent.precision(.fractionLength(0)))
       } else { Text("—").foregroundStyle(.secondary) }
      }
      if let stats {
       ProgressView(value: Double(stats.correct), total: Double(stats.attempts))
        .accessibilityHidden(true)
       Text(rPair(stats.correct, stats.attempts, z.language)).font(.caption).foregroundStyle(.secondary)
      }
     }
    }
   }
   Section(rT("rematch")) {
    if let mistakes = z.state.mistakes, !mistakes.isEmpty {
     Button { z.rematch(mistakes) } label: {
      HStack { Text(rT("rematch")); Spacer(); Text("\(mistakes.count)") }
     }.accessibilityIdentifier("notebook-rematch")
    } else { Text(rT("noMistakes")).foregroundStyle(.secondary) }
   }
   Section(rT("badges")) {
    ForEach(editorialTours, id: \.self) { tour in
     let awarded = z.state.completedTours?.contains(tour) == true
     Label(rT(tour), systemImage: awarded ? "rosette" : "lock")
      .foregroundStyle(awarded ? gGreen : .secondary)
      .accessibilityValue(rT(awarded ? "earned" : "locked"))
      .accessibilityIdentifier("badge-" + tour)
    }
   }
  }.navigationTitle(rT("notebook"))
 }
}

private struct gFactIndex: View {
 let language: String
 @State private var query: String

 init(language: String, query: String = "") {
  self.language = language
  _query = State(initialValue: query)
 }

 var body: some View {
  let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
  let matches = rLibrary().filter { needle.isEmpty || $0.id.localizedCaseInsensitiveContains(needle) }
  List {
   if matches.isEmpty { Text(rT("noMatchingID", language)).foregroundStyle(.secondary) }
   ForEach(matches) { question in
    NavigationLink {
     gFactDetail(question: question, language: language)
    } label: {
     VStack(alignment: .leading) {
      Text(question.ask(language))
      Text(question.id).font(.caption.monospaced()).foregroundStyle(.secondary)
     }
    }.accessibilityIdentifier("fact-row-" + question.id)
   }
  }.navigationTitle(rT("factIndex", language))
   .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(rT("searchID", language)))
   .autocorrectionDisabled().textInputAutocapitalization(.never)
 }
}

private struct gFactDetail: View {
 let question: rV
 let language: String

 var body: some View {
  ScrollView {
   gFact(question: question, language: language)
    .padding().frame(maxWidth: 680).frame(maxWidth: .infinity)
  }.background(radioPaper).navigationTitle(question.id)
 }
}

private struct gAttempt: Identifiable {
 let id: Int
 let question: rV
 let chosen: Int?
}

private func gAttempts(_ row: rPast, library: [rV]) -> [gAttempt] {
 let byID = Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0) })
 let picks = row.reviewPicks ?? []
 return (row.reviewIDs ?? []).enumerated().compactMap { index, id in
  guard let question = byID[id], picks.indices.contains(index) else { return nil }
  return gAttempt(id: index, question: question, chosen: picks[index] >= 0 ? picks[index] : nil)
 }
}

private struct gHistory: View {
 let row: rPast
 @ObservedObject var z: tZ

 var body: some View {
  let language = z.language
  ScrollView {
   LazyVStack(alignment: .leading, spacing: 16) {
    RadioPressMasthead(title: rT(row.who.isEmpty ? "review" : row.who, language), language: language)
    Text(rPair(row.hits, row.count, language) + " · " + rNumber(row.score, language) + " " + rT("points", language)).font(.headline)
    gReview(attempts: gAttempts(row, library: rLibrary() + z.imported), language: language)
   }.padding().frame(maxWidth: 920).frame(maxWidth: .infinity, alignment: .leading)
  }.background(gPaper).navigationTitle(rT(row.cat, language))
 }
}

private struct RadioPressMasthead: View {
 let title: String
 let language: String

 var body: some View {
  VStack(alignment: .leading, spacing: 6) {
   Rectangle().fill(radioInk).frame(height: 4).accessibilityHidden(true)
   Label(rT("radioPaper", language), systemImage: "newspaper")
    .font(.caption.monospaced().weight(.heavy)).foregroundStyle(radioRust)
   Text(title).font(.system(.title2, design: .serif).weight(.black))
    .accessibilityAddTraits(.isHeader)
   RadioRule()
  }.foregroundStyle(radioInk)
 }
}

private struct gReview: View {
 let attempts: [gAttempt]
 let language: String

 var body: some View {
  LazyVStack(alignment: .leading, spacing: 0) {
   ForEach(attempts) { attempt in
    let options = attempt.question.choices(language)
    let choice = attempt.chosen.flatMap { options.indices.contains($0) ? options[$0] : nil }
    gFact(question: attempt.question, language: language, printedAnswer: choice ?? rT("unanswered", language))
     .padding(.vertical, 16)
    RadioRule()
   }
  }.padding(.horizontal, 16).background(radioPaper)
 }
}

private struct gFact: View {
 let question: rV
 let language: String
 var printedAnswer: String? = nil

 var body: some View {
  let current = rQuestion(question)
  VStack(alignment: .leading, spacing: 11) {
   if printedAnswer == nil { RadioPressMasthead(title: rT("factIndex", language), language: language) }
   Text(current.ask(language)).font(.system(.title3, design: .serif).weight(.bold))
    .accessibilityAddTraits(.isHeader)
   if let printedAnswer { line("yourAnswer", printedAnswer, color: radioInk) }
   line("correctAnswer", current.choices(language)[current.answer], color: radioGreen)
   if let explanation = current.explanation?[language] ?? current.explanation?["en"] {
    Text(explanation).font(.system(.body, design: .serif))
     .padding(.leading, 10)
     .overlay(alignment: .leading) { Rectangle().fill(radioRust).frame(width: 2) }
   }
   ViewThatFits(in: .horizontal) {
    HStack(spacing: 10) { factID(current.id); date(current.checked); source(current) }
    VStack(alignment: .leading, spacing: 7) { factID(current.id); date(current.checked); source(current) }
   }.font(.caption.monospaced())
  }.frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(radioInk)
 }

 private func line(_ label: String, _ detail: String, color: Color) -> some View {
  Text(rT(label, language) + " · ").font(.caption.weight(.bold)).foregroundColor(color) +
  Text(detail).font(.subheadline.weight(.semibold)).foregroundColor(color)
 }

 private func factID(_ id: String) -> some View {
  Text(id).environment(\.layoutDirection, .leftToRight).textSelection(.enabled).accessibilityIdentifier("fact-id")
 }

 @ViewBuilder private func date(_ checked: String?) -> some View {
  if let checked {
   Text(rT("verifiedOn", language) + " " + rVerifiedDate(checked, language))
    .foregroundStyle(radioInk.opacity(0.74)).accessibilityIdentifier("fact-verified")
  }
 }

 @ViewBuilder private func source(_ card: rV) -> some View {
  if let url = card.sourceURL { Link(card.source, destination: url).foregroundStyle(radioGreen) }
  else { Text(card.source) }
 }
}

import CryptoKit
private enum Sealeb456 {
 struct Slip:Codable {let ids:[String];let picks:[Int];let time:[Int]}
 struct Card:Codable,Identifiable {let id:String;var points:[String:Int];var day:String?;var slip:Slip?;var signed:Bool?}
 struct Packet:Codable {let publicKey:Data;let content:Data;let signature:Data}
 static let prefix="FutebolQuizBR-2/"
 static func owner(_ pub:Data)->String {SHA256.hash(data:pub).map{String(format:"%02x",$0)}.joined()}
 static func pack(_ card:Card,key:Curve25519.Signing.PrivateKey)throws->String {
  let data=try JSONEncoder().encode(card)
  let authenticated=Data(prefix.utf8)+data
  let packet=Packet(publicKey:key.publicKey.rawRepresentation,content:data,signature:try key.signature(for:authenticated))
  return prefix+(try JSONEncoder().encode(packet)).base64EncodedString()
 }
 static func retaining(_ incoming:Card,in history:[Card])->[Card] {
  let normalized = incoming.id.lowercased()
  let others = history.filter { $0.id.lowercased() != normalized }
  let updated = others + [incoming]
  return Array(updated.filter { $0.signed == true }.suffix(80)) +
         Array(updated.filter { $0.signed != true }.suffix(40))
 }
 static func earlier(_ raw:String,allowed:Set<String>)->Card? {
  let older=String(prefix.dropLast(3))+"-1/"
  guard raw.hasPrefix(older),raw.utf8.count<=4000,let data=Data(base64Encoded:String(raw.dropFirst(older.count))),
    let item=try? JSONDecoder().decode(Card.self,from:data),UUID(uuidString:item.id) != nil,!item.points.isEmpty,
    item.points.keys.allSatisfy(allowed.contains),item.points.values.allSatisfy({(0...1000000000).contains($0)}) else{return nil}
  return Card(id:item.id,points:item.points,day:nil,slip:nil,signed:false)
 }
 static func unpack(_ raw:String)throws->Card {
  guard raw.hasPrefix(prefix),raw.utf8.count<=16384,let data=Data(base64Encoded:String(raw.dropFirst(prefix.count))) else{throw CocoaError(.fileReadCorruptFile)}
  let packet=try JSONDecoder().decode(Packet.self,from:data)
  let publicKey=try Curve25519.Signing.PublicKey(rawRepresentation:packet.publicKey)
  guard publicKey.isValidSignature(packet.signature,for:Data(prefix.utf8)+packet.content) else{throw CocoaError(.fileReadCorruptFile)}
  var item=try JSONDecoder().decode(Card.self,from:packet.content)
  guard item.id==owner(packet.publicKey) else{throw CocoaError(.fileReadCorruptFile)}
  item.signed=true;return item
 }
 static func total(_ slip:Slip?,answers:[String:Int])->Int? {
  guard let slip,slip.ids.count==10,Set(slip.ids).count==10,slip.picks.count==10,slip.time.count==10 else{return nil}
  var result=0
  for i in slip.ids.indices {
   guard let correct=answers[slip.ids[i]],(-1...3).contains(slip.picks[i]),(0...20).contains(slip.time[i]) else{return nil}
   if slip.picks[i]==correct {result+=100 + 2 * slip.time[i]}
  };return result
 }
}
private struct Rankeb456:View {
 typealias Card=Sealeb456.Card
 let points:[String:Int]
 let slips:[Sealeb456.Slip];let answers:[String:Int]
 @AppStorage("com.futebolquizbr.app.scorecard.signer.v2") private var identity=Data()
 @AppStorage("com.futebolquizbr.app.scorecard.cards") private var saved=Data()
 @Environment(\.locale) private var locale
 @State private var entry=""
 @State private var invalid=false
 private var words: [String] {
  ["scorecards", "shareScorecard", "pasteScorecard", "addScorecard", "you", "invalidScorecard"].map { rT($0) }
 }
 private var captions: [String] { ["earlierScorecards", "scorecardHow", "scorecardVerified"].map { rT($0) } }
 private var cards:[Card]{(try? JSONDecoder().decode([Card].self,from:saved)) ?? []}
 private var day:String {""}
 private var key:Curve25519.Signing.PrivateKey?{try? .init(rawRepresentation:identity)}
 private var mine:Card? {guard let key else{return nil};let best=slips.compactMap { slip in Sealeb456.total(slip,answers:answers).map{($0,slip)} }.max{$0.0<$1.0}
 guard let best else{return nil};return Card(id:Sealeb456.owner(key.publicKey.rawRepresentation),points:["★":best.0],day:nil,slip:best.1,signed:true)}
 private var shareText:String? {guard let key,let mine else{return nil};return try? Sealeb456.pack(mine,key:key)}
 private func accept(){
  let raw=entry.trimmingCharacters(in:.whitespacesAndNewlines)
  if let legacy=Sealeb456.earlier(raw,allowed:Set(points.keys)) {
   saved=(try? JSONEncoder().encode(Sealeb456.retaining(legacy,in:cards))) ?? saved;invalid=false;entry="";return
  }
  guard let item=try? Sealeb456.unpack(raw),item.id != mine?.id,item.id != key.map({Sealeb456.owner($0.publicKey.rawRepresentation)}),!item.points.isEmpty,item.points.keys.allSatisfy({points[$0] != nil}),item.points.values.allSatisfy({(0...1000000000).contains($0)}) ,let score=Sealeb456.total(item.slip,answers:answers),item.points==["★":score] else{invalid=true;return}
  var next=item
  if let old=cards.first(where:{$0.id==item.id && $0.signed==true}) {
   if (old.points["★"] ?? 0) > (item.points["★"] ?? 0) {next=old}
  }
  saved=(try? JSONEncoder().encode(Sealeb456.retaining(next,in:cards))) ?? saved;invalid=false;entry=""
 }
 var body:some View {VStack(alignment:.leading,spacing:12){
  Label(words[0],systemImage:"person.2").font(.headline)
  ForEach(points.keys.sorted(),id:\.self){category in
   Text(category).font(.caption.bold())
   let entries=([mine].compactMap{$0}+cards.filter{$0.signed==true}).filter{card in card.points[category] != nil && (category != "☀︎" || card.day==day)}
   ForEach(entries.sorted{let a=$0.points[category] ?? 0,b=$1.points[category] ?? 0;return a==b ? $0.id<$1.id:a>b}.prefix(10)){card in
    HStack{Text(card.id==mine?.id ? words[4]:String(card.id.prefix(8)));Spacer();Text(rNumber(card.points[category] ?? 0)).monospacedDigit()}
   }
  }
  if let shareText {ShareLink(item:shareText, subject:Text(rName), message:Text(rName)){Label(words[1],systemImage:"square.and.arrow.up")};Text(captions[2]).font(.caption).foregroundStyle(.secondary)}
  else {Text(captions[1]).font(.caption).foregroundStyle(.secondary)}
  if cards.contains(where:{$0.signed != true}){DisclosureGroup(captions[0]){ForEach(cards.filter{$0.signed != true}){card in Text(String(card.id.prefix(8))+" · "+card.points.keys.sorted().map{$0+" "+String(card.points[$0] ?? 0)}.joined(separator:"  "))}}}
  TextField(words[2],text:$entry).textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
  Button(words[3]){accept()}.disabled(entry.isEmpty)
  if invalid{Text(words[5]).foregroundStyle(.secondary).font(.caption)}
 }.onAppear{if key==nil{identity=Curve25519.Signing.PrivateKey().rawRepresentation}}}
}

private struct Duel14x4:View {
 let ids:[String];let play:([String])->Void
 @Environment(\.locale) private var locale
 @State private var code = String(UUID().uuidString.prefix(8))
 private var words: [String] { ["challengeCode", "playChallenge", "shareChallenge"].map { rT($0) } }
 private var seed: String? { rChallengeSeed(code) }
 private func order(_ id:String,_ seed:String)->UInt64 {var n:UInt64=14695981039346656037;for b in (seed+"|"+id).utf8{n=(n ^ UInt64(b)) &* 1099511628211};return n}
 var body:some View {VStack(alignment:.leading,spacing:14){
  TextField(words[0],text:$code).textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
  if let seed {
   ShareLink(item: rChallengeWirePrefix + String(seed.suffix(8)), subject: Text(rName), message: Text(rName)) {
    Label(words[2], systemImage: "square.and.arrow.up")
   }
  }
  Button(words[1]){guard let seed else{return};let sorted=Set(ids).sorted{let a=order($0,seed),b=order($1,seed);return a==b ? $0<$1:a<b};play(Array(sorted.prefix(10)))}.buttonStyle(.borderedProminent).disabled(seed==nil || Set(ids).count<10)
 }}
}
