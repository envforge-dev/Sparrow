import SwiftUI

struct PrivacyView:View {
 @AppStorage("history") private var history=""
 @AppStorage("practiceCorrect") private var correct=0
 @AppStorage("practiceAttempted") private var attempted=0
 @AppStorage("adaptivePractice") private var adaptive=""
 @AppStorage("calculatorDegrees") private var degrees=false
 @State private var confirm=false
 var body:some View {
  Form{
   Section("On-device processing"){
    Label("No account required",systemImage:"person.crop.circle")
    Label("No app-operated cloud solver",systemImage:"lock.shield")
    Text("MathForge processes mathematical expressions and selected images locally. It does not upload problem images to a MathForge server.")
     .font(.footnote).foregroundStyle(.secondary)
   }
   Section("Stored on this device"){
    LabeledContent("History entries",value:String(history.split(separator:"\n").count))
    LabeledContent("Practice attempts",value:String(attempted))
    Text("Calculation history, practice counters and the angle preference are stored using iOS app preferences. These may be included in system-managed device backups.")
     .font(.footnote).foregroundStyle(.secondary)
    Button("Reset stored app data",role:.destructive){confirm=true}
   }
   Section("Photos and sharing"){
    Text("Use the trash button in Scan Math to clear the current image and recognition results. Your original photo remains in Photos. iOS may retrieve an iCloud photo that you select.")
    Text("Copy and Share actions only run when you request them. Data shared to another app is governed by that app's settings.")
   }
  }.navigationTitle("Privacy")
   .confirmationDialog("Reset history, practice progress and calculator preferences?",isPresented:$confirm,titleVisibility:.visible){
    Button("Reset stored data",role:.destructive){history="";correct=0;attempted=0;adaptive="";degrees=false}
    Button("Cancel",role:.cancel){}
   }
 }
}
