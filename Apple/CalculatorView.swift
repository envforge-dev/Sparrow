import SwiftUI

struct CalculatorView: View {
 enum Keypad: String, CaseIterable { case basic = "Basic", scientific = "Scientific" }
 @State private var expression = ""
 @State private var answer: String?
 @State private var error: String?
 @State private var steps:[String] = []
 @State private var keypad = Keypad.basic
 @State private var historyPresented = false
 @State private var clearConfirmation = false
 @FocusState private var editing: Bool
 @AppStorage("calculatorDegrees") private var degrees = false
 @AppStorage("history") private var history = ""
 private let scientificKeys = ["sin","cos","tan","asin","acos","atan","sinh","cosh","tanh","sqrt","cbrt","^","ln","log","exp","!","π","e","abs","floor","ceil","(",")"]
 private let basicKeys = ["AC","(",")","⌫","7","8","9","÷","4","5","6","×","1","2","3","−","0",".","+","="]
 private let functions = Set(["sin","cos","tan","asin","acos","atan","sinh","cosh","tanh","sqrt","cbrt","ln","log","exp","abs","floor","ceil"])
 private var columns:[GridItem] { Array(repeating:GridItem(.flexible(minimum:44),spacing:8),count:4) }
 var body: some View {
  NavigationStack {
   ScrollView {
    VStack(alignment:.leading,spacing:20) {
     Picker("Calculator mode",selection:$keypad) {
      ForEach(Keypad.allCases,id:\.self){Text($0.rawValue).tag($0)}
     }.pickerStyle(.segmented)
     if keypad == .scientific {
      Picker("Angle unit",selection:$degrees) { Text("Radians").tag(false); Text("Degrees").tag(true) }.pickerStyle(.segmented)
     }
     VStack(alignment:.trailing,spacing:12) {
      TextField("Enter expression",text:$expression).font(.title2.monospaced()).multilineTextAlignment(.trailing)
       .autocorrectionDisabled().textInputAutocapitalization(.never).focused($editing).submitLabel(.done)
       .onSubmit { calculate(); editing = false }
       .accessibilityLabel("Mathematical expression")
      if let error = error {
       Label(error,systemImage:"exclamationmark.circle").font(.body).foregroundStyle(.red).frame(maxWidth:.infinity,alignment:.trailing)
        .accessibilityLabel("Calculation error: "+error)
      } else {
       Text(answer ?? "0").font(.system(.largeTitle,design:.rounded).weight(.medium)).monospacedDigit()
        .minimumScaleFactor(0.5).lineLimit(3).textSelection(.enabled)
        .accessibilityLabel("Result: "+(answer ?? "0"))
        .frame(maxWidth:.infinity,alignment:.trailing)
      }
      if let answer = answer {
       HStack {
        Spacer()
        Button { expression=answer } label: { Label("Use result",systemImage:"arrow.turn.down.left") }
         .labelStyle(.iconOnly).accessibilityLabel("Use result as expression")
        ShareLink(item:answer).labelStyle(.iconOnly).accessibilityLabel("Share result")
       }.buttonStyle(.borderless)
      }
     }.padding().background(.regularMaterial,in:RoundedRectangle(cornerRadius:16))
     if keypad == .scientific {
      LazyVGrid(columns:columns,spacing:8) {
       ForEach(scientificKeys,id:\.self){key in keyButton(key)}
      }
     }
     LazyVGrid(columns:columns,spacing:8) {
      ForEach(basicKeys,id:\.self){key in keyButton(key)}
     }
     if !steps.isEmpty {
      DisclosureGroup {
       VStack(alignment:.leading,spacing:12) {
        ForEach(Array(steps.enumerated()),id:\.offset){item in Text("\(item.offset+1). \(item.element)").font(.body).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)}
       }.padding(.vertical,8)
      } label: { Label("Calculation steps",systemImage:"list.number").font(.headline) }
     }
    }.padding()
   }.navigationTitle("Calculator")
    .toolbar {
     ToolbarItem(placement:.navigationBarTrailing) {
      Button { historyPresented = true } label: { Label("History",systemImage:"clock.arrow.circlepath") }
     }
     ToolbarItemGroup(placement:.keyboard) {
      Spacer()
      Button("Done") { editing = false }
     }
    }
    .sheet(isPresented:$historyPresented){historyView}
    .onChange(of:expression){_ in invalidate()}
    .onChange(of:degrees){_ in invalidate()}
  }
 }
 @ViewBuilder private func keyButton(_ key:String)->some View {
  if key == "=" {
   Button { press(key) } label: { keyLabel(key) }.buttonStyle(.borderedProminent).controlSize(.large).accessibilityLabel("Equals")
  } else {
   Button { press(key) } label: { keyLabel(key) }.buttonStyle(.bordered).controlSize(.large).accessibilityLabel(accessibleName(key))
  }
 }
 private func keyLabel(_ key:String)->some View {
  Text(key).font(.system(.body,design:.rounded).weight(.medium)).minimumScaleFactor(0.65).lineLimit(1).frame(maxWidth:.infinity,minHeight:44)
 }
 private func accessibleName(_ key:String)->String {
  switch key {
  case "AC": return "Clear all"
  case "⌫": return "Delete last character"
  case "÷": return "Divide"
  case "×": return "Multiply"
  case "−": return "Subtract"
  case "+": return "Add"
  case "^": return "Power"
  case "!": return "Factorial"
  case "(": return "Open parenthesis"
  case ")": return "Close parenthesis"
  case "π": return "Pi"
  case ".": return "Decimal point"
  default: return key
  }
 }
 private func press(_ key:String) {
  editing = false
  switch key {
  case "AC": expression = ""; invalidate()
  case "⌫": if !expression.isEmpty { expression.removeLast() }
  case "=": calculate()
  default: expression += functions.contains(key) ? key+"(" : key
  }
 }
 private func invalidate(){answer=nil;error=nil;steps=[]}
 private func calculate() {
  invalidate()
  do {
   let result = try Engine.solve(expression,degrees:degrees)
   let formatted = String(format:"%.12g",result.value)
   // Keep complete history records rather than truncating an expression mid-line.
   let line = expression.replacingOccurrences(of:"\n",with:" ")+" = "+formatted
   let previous = history.split(separator:"\n").prefix(99).map(String.init)
   history = ([line]+previous).joined(separator:"\n")
   answer=formatted;steps=result.steps
  } catch { self.error = error.localizedDescription }
 }
 private var historyView:some View {
  NavigationStack {
   List {
    if history.isEmpty { Label("No calculations yet",systemImage:"clock").foregroundStyle(.secondary) }
    ForEach(Array(history.split(separator:"\n").enumerated()),id:\.offset){item in
     Text(String(item.element)).textSelection(.enabled)
    }
   }.navigationTitle("History")
    .toolbar {
     ToolbarItem(placement:.cancellationAction){Button("Done"){historyPresented=false}}
     ToolbarItem(placement:.primaryAction){Button(role:.destructive){clearConfirmation=true} label:{Label("Clear history",systemImage:"trash")}.disabled(history.isEmpty)}
    }
    .confirmationDialog("Clear calculation history?",isPresented:$clearConfirmation,titleVisibility:.visible) {
     Button("Clear history",role:.destructive){history=""}
     Button("Cancel",role:.cancel){}
    }
  }
 }
}
