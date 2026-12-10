import SwiftUI

@main struct MathForgeApp: App {
 var body: some Scene { WindowGroup { Workspace() } }
}
struct Workspace: View {
 var body: some View {
  TabView {
   CalculatorView().tabItem { Label("Calculate",systemImage:"plus.forwardslash.minus") }
   SolverView().tabItem { Label("Solver",systemImage:"function") }
   ScanView().tabItem { Label("Scan",systemImage:"viewfinder") }
   GraphView().tabItem { Label("Graph",systemImage:"chart.xyaxis.line") }
   TutorView().tabItem { Label("Learn",systemImage:"graduationcap") }
  }
 }
}
