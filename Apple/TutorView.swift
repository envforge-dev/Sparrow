import SwiftUI
struct TutorView: View {
 @State private var topic = PracticeTopic.arithmetic
 @State private var question = Practice.question(.arithmetic,a:3,b:4)
 @State private var input = ""
 @State private var submitted = false
 @State private var hint = false
 @AppStorage("practiceCorrect") private var correct = 0
 @AppStorage("practiceAttempted") private var attempted = 0
 var body: some View {
  NavigationStack {
   ScrollView {
    VStack(alignment:.leading,spacing:20) {
     Label("Learn by doing",systemImage:"graduationcap").font(.headline)
     Text("Practice offline with worked explanations.").foregroundStyle(.secondary)
     HStack {
      VStack(alignment:.leading){Text("Correct").font(.caption);Text("\(correct)").font(.largeTitle.monospacedDigit())}
      Spacer()
      VStack(alignment:.leading){Text("Attempted").font(.caption);Text("\(attempted)").font(.largeTitle.monospacedDigit())}
     }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:20))
     Picker("Topic",selection:$topic){ForEach(PracticeTopic.allCases,id:\.self){Text($0.rawValue).tag($0)}}
     Text(question.prompt).font(.system(size:34,weight:.medium,design:.rounded)).frame(maxWidth:.infinity,minHeight:100).background(.thinMaterial,in:RoundedRectangle(cornerRadius:20))
     TextField("Your answer",text:$input).textFieldStyle(.roundedBorder).autocorrectionDisabled().disabled(submitted)
     Button("Check answer"){
      guard !submitted else{return}
      submitted=true;attempted+=1;if question.accepts(input){correct+=1}
     }.buttonStyle(.borderedProminent).disabled(input.isEmpty || submitted)
     Button(hint ? "Hide hint" : "Show hint"){hint.toggle()}.buttonStyle(.bordered)
     if hint { Text(question.hint).foregroundStyle(.secondary) }
     if submitted {
      Label(question.accepts(input) ? "Correct!" : "Review the solution",systemImage:question.accepts(input) ? "checkmark.circle" : "book").font(.headline)
      ForEach(Array(question.explanation.enumerated()),id:\.offset){item in Text("\(item.offset+1). \(item.element)")}
     }
     Button("Next question"){next()}.buttonStyle(.bordered)
    }.padding()
   }.navigationTitle("Learn").onChange(of:topic){_ in next()}
  }
 }
 func next(){question=Practice.question(topic,a:Int.random(in:1...12),b:Int.random(in:1...12));input="";submitted=false;hint=false}
}
