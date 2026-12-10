import SwiftUI
import UIKit

struct CalculatorView: View {
 @State private var expression = ""
 @State private var answer: String?
 @State private var reusableAnswer: String?
 @State private var error: String?
 @State private var steps:[String] = []
 @State private var scientific = false
 @State private var historyPresented = false
 @State private var clearConfirmation = false
 @FocusState private var editing: Bool
 @AppStorage("calculatorDegrees") private var degrees = false
 @AppStorage("history") private var history = ""
 @Environment(\.colorScheme) private var scheme
 @Environment(\.accessibilityContrast) private var contrast
 @Environment(\.dynamicTypeSize) private var dynamicType
 @ScaledMetric(relativeTo:.largeTitle) private var displaySize=76.0
 private let rows = [["AC","±","%","÷"],["7","8","9","×"],["4","5","6","−"],["1","2","3","+"],["()","0",".","="]]
 private let functions = ["sin","cos","tan","asin","acos","atan","sinh","cosh","tanh","sqrt","cbrt","^","ln","log","exp","!","π","e","abs","floor","ceil","log2","asinh","acosh","atanh","round","gcd","lcm","ncr","npr","mod","logbase","(",")",","]
 private let functionNames = Set(["sin","cos","tan","asin","acos","atan","sinh","cosh","tanh","sqrt","cbrt","ln","log","exp","abs","floor","ceil","log2","asinh","acosh","atanh","round","gcd","lcm","ncr","npr","mod","logbase"])
 private let operators = Set(["÷","×","−","+","="])
 private let controls = Set(["AC","±","%"])
 var body:some View {
  NavigationStack {
   GeometryReader { geometry in
    let width = min(max(0,geometry.size.width-32),420)
    let diameter = min(94,max(44,(width-30)/4))
    ScrollView {
     VStack(spacing:12) {
      display.frame(minHeight:scientific ? 108 : 132,alignment:.bottomTrailing)
      if scientific { scientificPanel }
      VStack(spacing:10) {
       ForEach(rows.indices,id:\.self) { index in
        HStack(spacing:10) {
         ForEach(rows[index],id:\.self) { key in roundKey(key,diameter:diameter) }
        }
       }
      }
      if !steps.isEmpty {
       DisclosureGroup {
        VStack(alignment:.leading,spacing:12) {
         ForEach(Array(steps.enumerated()),id:\.offset){ item in Text("\(item.offset+1). \(item.element)").textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }
        }.padding(.vertical,8)
       } label:{Label("Calculation steps",systemImage:"list.number").font(.headline)}
       .padding(.vertical,8)
      }
     }.frame(maxWidth:420)
      .frame(maxWidth:.infinity)
      .frame(minHeight:scientific ? 0 : max(0,geometry.size.height-24),alignment:.bottom)
      .padding(.horizontal,16).padding(.vertical,12)
    }
   }
   .navigationTitle("Calculator").navigationBarTitleDisplayMode(.inline)
   .toolbar {
    ToolbarItem(placement:.navigationBarLeading) {
     Menu {
      Button { scientific=false } label:{Label("Basic",systemImage:scientific ? "circle" : "checkmark.circle")}
      Button { scientific=true } label:{Label("Scientific",systemImage:scientific ? "checkmark.circle" : "circle")}
     } label:{Image(systemName:"calculator").font(.title3).accessibilityLabel("Calculator mode")}
    }
    ToolbarItemGroup(placement:.navigationBarTrailing) {
     Button { press("⌫") } label:{Image(systemName:"delete.left").accessibilityLabel("Delete last character")}
     Button { historyPresented=true } label:{Image(systemName:"clock").accessibilityLabel("History")}.accessibilityIdentifier("calculator.history")
    }
    ToolbarItemGroup(placement:.keyboard) { Spacer();Button("Done"){editing=false} }
   }
   .sheet(isPresented:$historyPresented){historyView}
  }
 }
 private var display:some View {
  VStack(alignment:.trailing,spacing:8) {
   if answer != nil || error != nil {
    Text(expression).font(.title2).foregroundStyle(.secondary).lineLimit(2).frame(maxWidth:.infinity,alignment:.trailing).textSelection(.enabled)
   }
   if let error = error {
    Text(error).font(.title3).foregroundStyle(.red).frame(maxWidth:.infinity,alignment:.trailing).accessibilityLabel("Calculation error: "+error)
   } else if let answer = answer {
    Text(answer).font(.system(size:min(displaySize,dynamicType.isAccessibilitySize ? 128 : 96),weight:.light)).monospacedDigit().minimumScaleFactor(0.25).lineLimit(2).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.trailing).accessibilityLabel("Result: "+answer).accessibilityIdentifier("calculator.result")
   } else {
    TextField("0",text:$expression).font(.system(size:min(displaySize,dynamicType.isAccessibilitySize ? 128 : 96),weight:.light)).monospacedDigit().minimumScaleFactor(0.25).multilineTextAlignment(.trailing).autocorrectionDisabled().textInputAutocapitalization(.never).focused($editing).submitLabel(.done).onSubmit{calculate();editing=false}.accessibilityLabel("Expression")
   }
   if let answer = answer {
    HStack(spacing:18) {
     Spacer()
     Button { expression=reusableAnswer ?? answer;invalidate() } label:{Image(systemName:"arrow.turn.down.left").accessibilityLabel("Use result")}
     ShareLink(item:answer).labelStyle(.iconOnly).accessibilityLabel("Share result")
    }.font(.subheadline)
   }
  }.padding(.horizontal,4)
 }
 private var scientificPanel:some View {
  VStack(spacing:10) {
   Picker("Angle unit",selection:$degrees){Text("Rad").tag(false);Text("Deg").tag(true)}.pickerStyle(.segmented).onChange(of:degrees){_ in invalidate()}
   LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:dynamicType.isAccessibilitySize ? 2 : 4),spacing:6) {
    ForEach(functions,id:\.self){key in
     Button{press(key)}label:{Text(key).font(.body).lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth:.infinity,minHeight:44).background(numberFill,in:Capsule())}.buttonStyle(KeyPressStyle()).foregroundStyle(Color.primary).accessibilityLabel(accessibleName(key))
    }
   }
  }
 }
 private var numberFill:Color { scheme == .dark ? Color(uiColor:.systemGray5) : Color(uiColor:.systemGray6) }
 private var controlFill:Color { scheme == .dark ? Color(uiColor:.systemGray3) : Color(uiColor:.systemGray4) }
 private func roundKey(_ key:String,diameter:CGFloat)->some View {
  Button { press(key) } label:{
   Text(key).font(.system(size:diameter*0.43,weight:.regular)).minimumScaleFactor(0.5).lineLimit(1)
    .foregroundStyle(operators.contains(key) ? (contrast == .increased ? Color.black : Color.white) : Color.primary)
    .frame(width:diameter,height:diameter)
    .background(operators.contains(key) ? Color(uiColor:.systemOrange) : controls.contains(key) ? controlFill : numberFill,in:Circle())
    .contentShape(Circle())
  }.buttonStyle(KeyPressStyle()).accessibilityLabel(accessibleName(key)).accessibilityIdentifier("calculator.key."+key)
 }
 private func accessibleName(_ key:String)->String {
  switch key {
  case "AC":return "Clear all"
  case "±":return "Change sign of expression"
  case "%":return "Divide expression by one hundred"
  case "()":return "Insert parenthesis"
  case "⌫":return "Delete last character"
  case "÷":return "Divide"
  case "×":return "Multiply"
  case "−":return "Subtract"
  case "+":return "Add"
  case "=":return "Equals"
  case "^":return "Power"
  case "!":return "Factorial"
  case "(":return "Open parenthesis"
  case ")":return "Close parenthesis"
  case "π":return "Pi"
  case ".":return "Decimal point"
  case ",":return "Function argument separator"
  case "ncr":return "Combinations"
  case "npr":return "Permutations"
  case "logbase":return "Logarithm with specified base"
  case "sin":return "Sine"
  case "cos":return "Cosine"
  case "tan":return "Tangent"
  case "asin":return "Inverse sine"
  case "acos":return "Inverse cosine"
  case "atan":return "Inverse tangent"
  case "sinh":return "Hyperbolic sine"
  case "cosh":return "Hyperbolic cosine"
  case "tanh":return "Hyperbolic tangent"
  case "asinh":return "Inverse hyperbolic sine"
  case "acosh":return "Inverse hyperbolic cosine"
  case "atanh":return "Inverse hyperbolic tangent"
  case "sqrt":return "Square root"
  case "cbrt":return "Cube root"
  case "ln":return "Natural logarithm"
  case "log":return "Base ten logarithm"
  case "log2":return "Base two logarithm"
  case "exp":return "Exponential"
  case "abs":return "Absolute value"
  case "gcd":return "Greatest common divisor"
  case "lcm":return "Least common multiple"
  case "mod":return "Remainder"
  case "e":return "Euler’s number"
  default:return key
  }
 }
 private func press(_ key:String) {
  editing=false
  if key=="AC"{expression="";invalidate();return}
  if key=="="{calculate();return}
  if let previous=reusableAnswer {
   expression=(operators.contains(key) || ["±","%","!","^","⌫"].contains(key)) ? previous : ""
  }
  let before=expression
  invalidate()
  switch key {
  case "⌫":if !expression.isEmpty{expression.removeLast()}
  case "±":if !expression.isEmpty{expression="-("+expression+")"}
  case "%":if !expression.isEmpty{expression="("+expression+")/100"}
  case "()":
   let opens=expression.filter{$0=="("}.count, closes=expression.filter{$0==")"}.count
   if opens>closes,let last=expression.last,last.isNumber || last==")" || last=="π" || last=="e" || last=="!" {expression+=")"}
   else {if let last=expression.last,last.isNumber || last==")" || last=="π" || last=="e" || last=="!"{expression+="×"};expression+="("}
  default:expression += functionNames.contains(key) ? key+"(" : key
  }
  if key != "⌫",expression.utf8.prefix(2049).count>2048 || key != "⌫" && expression.prefix(513).count>512 {expression=before;error="Expression is too long."}
 }
 private func invalidate(){answer=nil;reusableAnswer=nil;error=nil;steps=[]}
 private func calculate() {
  guard !expression.isEmpty else{return}
  invalidate()
  do {
   let result=try Engine.solve(expression,degrees:degrees)
   let formatted=String(format:"%.12g",result.value)
   let line=expression.replacingOccurrences(of:"\n",with:" ")+" = "+formatted
   let previous=history.utf8.prefix(262144).count==history.utf8.count ? history.split(separator:"\n").prefix(99).map(String.init) : []
   history=([line]+previous).joined(separator:"\n")
   answer=formatted;reusableAnswer=String(result.value);steps=result.steps
   if UIAccessibility.isVoiceOverRunning{UIAccessibility.post(notification:.announcement,argument:"Result: "+formatted)}
  }catch{self.error=error.localizedDescription;if UIAccessibility.isVoiceOverRunning{UIAccessibility.post(notification:.announcement,argument:error.localizedDescription)}}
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

private struct KeyPressStyle:ButtonStyle {
 @Environment(\.accessibilityReduceMotion) private var reduceMotion
 func makeBody(configuration:Configuration)->some View {
  configuration.label.opacity(configuration.isPressed ? 0.65 : 1).scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
 }
}
