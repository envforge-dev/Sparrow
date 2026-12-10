import SwiftUI
import PhotosUI
import Vision
import UIKit
struct ScanView: View {
 @State private var photo: PhotosPickerItem?
 @State private var camera = false
 @State private var recognized = ""
 @State private var status = ""
 @State private var result: WorkedResult?
 @State private var preview: UIImage?
 @State private var requestID = UUID()
 var body: some View {
  NavigationStack {
   ScrollView {
    VStack(alignment:.leading,spacing:20) {
     if let preview = preview { Image(uiImage:preview).resizable().scaledToFit().frame(maxHeight:240).clipShape(RoundedRectangle(cornerRadius:20)) }
     else { Image(systemName:"viewfinder").font(.system(size:72,weight:.ultraLight)).frame(maxWidth:.infinity,minHeight:140).foregroundStyle(.tint) }
     Button { camera = true } label: { Label("Take photo",systemImage:"camera").frame(maxWidth:.infinity) }.buttonStyle(.borderedProminent).disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
     PhotosPicker(selection:$photo,matching:.images) { Label("Choose photo",systemImage:"photo").frame(maxWidth:.infinity) }.buttonStyle(.bordered)
     Text(status).font(.caption).foregroundStyle(.secondary)
     Text("Review equation").font(.headline)
     TextField("e.g. x²−5x+6=0",text:$recognized,axis:.vertical).textFieldStyle(.roundedBorder).autocorrectionDisabled().onChange(of:recognized){_ in result = nil}
     Button("Solve") {
      do { result = try Equation.solve(recognized); status = "" }
      catch { result = nil; status = error.localizedDescription }
     }.buttonStyle(.borderedProminent).disabled(recognized.isEmpty)
     if let result = result {
      Text(result.answer).font(.largeTitle.monospaced()).textSelection(.enabled)
      Text("Explanation").font(.headline)
      ForEach(Array(result.steps.enumerated()),id:\.offset) { item in Text("\(item.offset+1). \(item.element)") }
     }
     Text("Supports arithmetic and linear or quadratic polynomial equations in x. Review OCR carefully; complex layouts and word problems are not yet supported.").font(.footnote).foregroundStyle(.secondary)
    }.padding()
   }.navigationTitle("Scan Math")
    .sheet(isPresented:$camera) { CameraCapture { image in camera = false; if let image = image { recognize(image) } }.ignoresSafeArea() }
    .task(id:photo) {
     guard let photo = photo else { return }
     do {
      guard let data = try await photo.loadTransferable(type:Data.self),let image = UIImage(data:data) else { throw MathError.invalid }
      guard !Task.isCancelled else { return }
      recognize(image)
     } catch { if !Task.isCancelled { status = error.localizedDescription } }
    }
  }
 }
 func recognize(_ image:UIImage) {
  preview = image; recognized = ""; result = nil; status = "Recognizing text…"
  let id = UUID(); requestID = id
  guard let data = image.jpegData(compressionQuality:0.9) else { status = "Cannot read image"; return }
  Task {
   let text = await Task.detached(priority:.userInitiated) { () -> String? in
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    do {
     try VNImageRequestHandler(data:data).perform([request])
     return (request.results ?? []).compactMap{$0.topCandidates(1).first?.string}.joined(separator:" ")
    } catch { return nil }
   }.value
   guard requestID == id else { return }
   recognized = text ?? ""
   status = recognized.isEmpty ? "No readable text. Try another image or enter the equation manually." : "Check the detected expression before solving."
  }
 }
}
struct CameraCapture: UIViewControllerRepresentable {
 let completion:(UIImage?)->Void
 func makeCoordinator()->Coordinator { Coordinator(completion) }
 func makeUIViewController(context:Context)->UIImagePickerController {
  let picker = UIImagePickerController(); picker.sourceType = .camera; picker.delegate = context.coordinator; return picker
 }
 func updateUIViewController(_ controller:UIImagePickerController,context:Context) {}
 final class Coordinator:NSObject,UIImagePickerControllerDelegate,UINavigationControllerDelegate {
  let completion:(UIImage?)->Void
  init(_ completion:@escaping(UIImage?)->Void){self.completion=completion}
  func imagePickerControllerDidCancel(_ picker:UIImagePickerController){completion(nil)}
  func imagePickerController(_ picker:UIImagePickerController,didFinishPickingMediaWithInfo info:[UIImagePickerController.InfoKey:Any]){completion(info[.originalImage] as? UIImage)}
 }
}
