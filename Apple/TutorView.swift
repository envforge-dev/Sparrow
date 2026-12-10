import SwiftUI
import UIKit
struct TutorView: View {
 @State private var topic = PracticeTopic.arithmetic
 @State private var question = Practice.question(.arithmetic,a:3,b:4)
 @State private var input = ""
 @State private var submitted = false
 @State private var hint = false
 @AppStorage("adaptivePractice") private var adaptive=""
 @State private var questionLevel=1
 @State private var usedHint=false
 @ScaledMetric(relativeTo:.title) private var questionSize=34.0
 @AppStorage("practiceCorrect") private var correct = 0
 @AppStorage("practiceAttempted") private var attempted = 0
 var body: some View {
  NavigationStack {
   ScrollView {
    VStack(alignment:.leading,spacing:20) {
     Label("Learn by doing",systemImage:"graduationcap").font(.headline)
     Text("Practice offline with adaptive difficulty and worked explanations.").foregroundStyle(.secondary)
     HStack {
      VStack(alignment:.leading){Text("Correct").font(.caption);Text("\(correct)").font(.largeTitle.monospacedDigit())}
      Spacer()
      VStack(alignment:.leading){Text("Attempted").font(.caption);Text("\(attempted)").font(.largeTitle.monospacedDigit())}
     }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:20))
     Picker("Topic",selection:$topic){ForEach(PracticeTopic.allCases,id:\.self){Text($0.rawValue).tag($0)}}
     HStack {
      Label("Level "+String(questionLevel),systemImage:"chart.bar")
      Spacer()
      Text("Topic accuracy: "+topicAccuracy).foregroundStyle(.secondary)
     }.font(.subheadline)
     Text(question.prompt).font(.system(size:questionSize,weight:.medium,design:.rounded)).accessibilityLabel("Practice question: "+question.prompt).frame(maxWidth:.infinity,minHeight:100).background(.thinMaterial,in:RoundedRectangle(cornerRadius:20))
     TextField("Your answer",text:$input).textFieldStyle(.roundedBorder).autocorrectionDisabled().disabled(submitted)
     Button("Check answer"){
      guard !submitted else{return}
      submitted=true;let accepted=question.accepts(input)
      if attempted<Int.max{attempted+=1};if accepted && correct<Int.max{correct+=1}
      var profile=AdaptivePractice.decode(adaptive)
      profile.record(topic:topic,correct:accepted,usedHint:usedHint)
      adaptive=profile.encoded()
      if UIAccessibility.isVoiceOverRunning{UIAccessibility.post(notification:.announcement,argument:accepted ? "Correct" : "Review the solution")}
     }.buttonStyle(.borderedProminent).disabled(input.isEmpty || submitted)
     Button(hint ? "Hide hint" : "Show hint"){hint.toggle();if hint{usedHint=true}}.buttonStyle(.bordered).disabled(submitted)
     if hint { Text(question.hint).foregroundStyle(.secondary) }
     if submitted {
      Label(question.accepts(input) ? "Correct!" : "Review the solution",systemImage:question.accepts(input) ? "checkmark.circle" : "book").font(.headline)
      ForEach(Array(question.explanation.enumerated()),id:\.offset){item in Text("\(item.offset+1). \(item.element)")}
     }
     Button("Next question"){next()}.buttonStyle(.bordered)
    }.padding()
   }.navigationTitle("Learn").onChange(of:topic){_ in next()}.onAppear{if !submitted{next()}}
  }
 }
 private var topicAccuracy:String {
  let stats=AdaptivePractice.decode(adaptive).stats(topic)
  return stats.attempts==0 ? "—" : String(Int(100*Double(stats.correct)/Double(stats.attempts)))+"%"
 }
 func next(){
  questionLevel=AdaptivePractice.decode(adaptive).stats(topic).level
  let range=questionLevel==1 ? 1...4 : questionLevel==2 ? 5...8 : 9...12
  question=Practice.question(topic,a:Int.random(in:range),b:Int.random(in:range))
  input="";submitted=false;hint=false;usedHint=false
 }
}
