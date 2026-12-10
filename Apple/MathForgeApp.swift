import SwiftUI
import PhotosUI
import Vision
import UIKit

@main struct MathForgeApp: App {
 var body: some Scene { WindowGroup { Workspace().tint(.purple) } }
}
struct Workspace: View {
 @State private var expression = ""
 @State private var answer = ""
 @State private var steps: [String] = []
 @State private var degrees = false
 @AppStorage("history") private var history = ""
 let keys = ["sin","cos","tan","sqrt","log","ln","π","e","(",")","^","abs","7","8","9","÷","4","5","6","×","1","2","3","−","AC","0",".","+","⌫","="]
 var body: some View {
  TabView {
   NavigationStack {
    ScrollView {
     VStack(alignment: .trailing, spacing: 16) {
      Toggle("Degrees", isOn: $degrees)
      TextField("Enter expression", text: $expression).font(.title2.monospaced()).multilineTextAlignment(.trailing).autocorrectionDisabled().textInputAutocapitalization(.never)
      Text(answer.isEmpty ? "0" : answer).font(.system(size: 48, weight: .light, design: .monospaced)).minimumScaleFactor(0.4).lineLimit(2).accessibilityLabel("Result " + answer)
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 9) {
       ForEach(keys, id: \.self) { key in
        Button { press(key) } label: {
         Text(key).font(.title3.weight(.medium)).frame(maxWidth: .infinity, minHeight: 48)
          .background(key == "=" ? Color.purple : Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 19))
          .foregroundStyle(key == "=" ? Color.white : Color.primary)
        }.buttonStyle(.plain)
       }
      }
      if !steps.isEmpty {
       VStack(alignment: .leading, spacing: 12) {
        Text("Explanation").font(.headline)
        ForEach(Array(steps.enumerated()), id: \.offset) { item in Text("\(item.offset + 1). \(item.element)").font(.body.monospaced()) }
       }.frame(maxWidth: .infinity, alignment: .leading)
      }
     }.padding()
    }.navigationTitle("Calculator")
   }.tabItem { Label("Calculate", systemImage: "plus.forwardslash.minus") }
   SolverView().tabItem { Label("Solver", systemImage: "function") }
   ScanView().tabItem { Label("Scan", systemImage: "viewfinder") }
   GraphView().tabItem { Label("Graph", systemImage: "chart.xyaxis.line") }
   TutorView().tabItem { Label("Learn", systemImage: "graduationcap") }
   NavigationStack {
    List {
     ForEach(Array(history.split(separator: "\n").enumerated()), id: \.offset) { item in Text(String(item.element)) }
     Button("Clear history", role: .destructive) { history = "" }
    }.navigationTitle("History")
   }.tabItem { Label("History", systemImage: "clock") }
  }
 }
 func press(_ key: String) {
  switch key {
  case "AC": expression = ""; answer = ""; steps = []
  case "⌫": if !expression.isEmpty { expression.removeLast() }
  case "=": calculate()
  case "sin","cos","tan","sqrt","log","ln","abs": expression += key + "("
  default: expression += key
  }
 }
 func calculate() {
  do {
   let result = try Engine.solve(expression, degrees: degrees)
   answer = String(format: "%.12g", result.value)
   steps = result.steps
   history = String((expression + " = " + answer + "\n" + history).prefix(20000))
  } catch { answer = error.localizedDescription; steps = [] }
 }
}
