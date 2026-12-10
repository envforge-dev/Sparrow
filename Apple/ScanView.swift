import SwiftUI
import PhotosUI
import Vision
import UIKit
import ImageIO

struct ScanView: View {
 @State private var photo: PhotosPickerItem?
 @State private var camera = false
 @State private var handwriting = false
 @State private var recognized = ""
 @State private var status = ""
 @State private var result: WorkedResult?
 @State private var preview: UIImage?
 @State private var requestID = UUID()
 @State private var candidates:[RecognizedLine] = []
 @State private var busy = false
 @State private var recognitionTask:Task<Void,Never>?
 @State private var degrees = false
 var body: some View {
  NavigationStack {
   ScrollView {
    VStack(alignment:.leading,spacing:20) {
     if let preview = preview {
      Image(uiImage:preview).resizable().scaledToFit().frame(maxHeight:250).frame(maxWidth:.infinity)
       .clipShape(RoundedRectangle(cornerRadius:16)).accessibilityLabel("Selected mathematics problem")
     } else {
      VStack(spacing:12) {
       Image(systemName:"viewfinder").font(.system(size:60,weight:.ultraLight)).foregroundStyle(.tint)
       Text("Capture or choose a problem").font(.headline)
       Text("Recognition happens on your device.").font(.subheadline).foregroundStyle(.secondary)
      }.frame(maxWidth:.infinity,minHeight:160)
     }
     HStack {
      Button { camera=true } label:{Label("Camera",systemImage:"camera").frame(maxWidth:.infinity)}
       .buttonStyle(.borderedProminent).disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
      PhotosPicker(selection:$photo,matching:.images){Label("Photos",systemImage:"photo").frame(maxWidth:.infinity)}.buttonStyle(.bordered)
     }
     Button { handwriting=true } label:{Label("Write a problem",systemImage:"pencil.tip").frame(maxWidth:.infinity)}.buttonStyle(.bordered)
     if busy { HStack{ProgressView();Text("Recognizing problem…");Spacer();Button("Cancel"){cancelRecognition()}} }
     if !status.isEmpty{Text(status).font(.subheadline).foregroundStyle(.secondary)}
     if !candidates.isEmpty {
      VStack(alignment:.leading,spacing:8){
       Text("Select a detected line").font(.headline)
       ForEach(Array(candidates.enumerated()),id:\.offset){item in
        Button {
         recognized=item.element.text
         result=nil
        } label:{
         HStack{
          Text(item.element.text).font(.body.monospaced()).multilineTextAlignment(.leading)
          Spacer()
          if recognized==item.element.text{Image(systemName:"checkmark.circle.fill")}
          else{Image(systemName:"circle").foregroundStyle(.secondary)}
         }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,4)
        }.buttonStyle(.bordered).accessibilityLabel("Select "+item.element.text)
        if !item.element.alternatives.isEmpty {
         Menu("Other possible readings") {
          ForEach(item.element.alternatives,id:\.self){ alternative in Button(alternative){recognized=alternative;result=nil} }
         }.font(.caption)
        }
        if item.element.confidence<0.6{Text("Low recognition confidence — review carefully.").font(.caption).foregroundStyle(.secondary)}
       }
      }
     }
     Text("Review problem").font(.headline)
     TextField("e.g. x² − 5x + 6 = 0",text:$recognized,axis:.vertical).textFieldStyle(.roundedBorder).accessibilityLabel("Review recognized mathematical expression")
      .autocorrectionDisabled().textInputAutocapitalization(.never).onChange(of:recognized){_ in result=nil}
     Picker("Angle unit",selection:$degrees){Text("Radians").tag(false);Text("Degrees").tag(true)}
      .pickerStyle(.segmented).onChange(of:degrees){_ in result=nil}
     Button {
      do {result=try PhotoProblem.solve(recognized,degrees:degrees);status=""}
      catch {result=nil;status=error.localizedDescription}
     } label:{Text("Solve problem").frame(maxWidth:.infinity)}.buttonStyle(.borderedProminent)
      .disabled(busy || recognized.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
     if let result=result {
      VStack(alignment:.leading,spacing:12) {
       Text("Solution").font(.headline)
       Text(result.answer).font(.title.monospaced()).textSelection(.enabled).accessibilityLabel("Solution: "+result.answer)
       ShareLink(item:recognized+"\n"+result.answer+"\n"+result.steps.joined(separator:"\n"))
       Text("Explanation").font(.headline)
       ForEach(Array(result.steps.enumerated()),id:\.offset){item in Text("\(item.offset+1). \(item.element)").textSelection(.enabled)}
      }.frame(maxWidth:.infinity,alignment:.leading)
     }
     Text("Review every symbol. Supports individual arithmetic expressions and linear or quadratic polynomial equations in x. Handwriting accuracy varies; stacked fractions, diagrams and word problems require manual transcription.").font(.footnote).foregroundStyle(.secondary)
    }.padding()
   }.navigationTitle("Scan Math")
    .sheet(isPresented:$camera){CameraCapture{image in camera=false;if let image=image{recognize(image)}}.ignoresSafeArea()}
    .sheet(isPresented:$handwriting){HandwritingView{image in handwriting=false;recognize(image)}}
    .task(id:photo){
     guard let photo=photo else{return}
     cancelRecognition()
     let id=UUID();requestID=id;busy=true;preview=nil;candidates=[];recognized="";result=nil
     do {
      guard let data=try await photo.loadTransferable(type:Data.self),!Task.isCancelled,requestID==id else {if requestID==id{busy=false};return}
      guard data.count<=64*1024*1024 else {busy=false;status="This photo is too large. Choose a smaller image.";return}
      guard let source=CGImageSourceCreateWithData(data as CFData,nil),
       let cg=CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:2000] as CFDictionary) else {throw MathError.invalid}
      recognize(UIImage(cgImage:cg))
     } catch {if requestID==id,!Task.isCancelled{busy=false;status=error.localizedDescription}}
    }
    .onDisappear{cancelRecognition()}
    .toolbar {
     ToolbarItem(placement:.navigationBarTrailing){
      Button { clearScan() } label:{Label("Clear scan",systemImage:"trash").accessibilityLabel("Clear current scan")}
       .disabled(preview==nil && recognized.isEmpty && !busy)
     }
    }
  }
 }
 private func clearScan(){
  cancelRecognition();photo=nil;preview=nil;candidates=[];recognized="";result=nil;status=""
 }
 private func cancelRecognition(){requestID=UUID();recognitionTask?.cancel();recognitionTask=nil;busy=false}
 private func recognize(_ image:UIImage){
  cancelRecognition()
  preview=nil;recognized="";result=nil;candidates=[];busy=true;status=""
  let id=UUID();requestID=id
  let ratio=min(1,2000/max(1,max(image.size.width,image.size.height)))
  let size=CGSize(width:max(1,image.size.width*ratio),height:max(1,image.size.height*ratio))
  let format=UIGraphicsImageRendererFormat();format.scale=1
  let upright=UIGraphicsImageRenderer(size:size,format:format).image{_ in image.draw(in:CGRect(origin:.zero,size:size))}
  preview=upright
  guard let data=upright.jpegData(compressionQuality:0.92) else {busy=false;status="Unable to read image.";return}
  recognitionTask=Task {
   let worker=Task.detached(priority:.userInitiated){()->[RecognizedLine] in
    guard !Task.isCancelled else{return []}
    let request=VNRecognizeTextRequest()
    request.recognitionLevel = .accurate;request.usesLanguageCorrection=false
    do{
     try VNImageRequestHandler(data:data).perform([request])
     guard !Task.isCancelled else{return []}
     return (request.results ?? []).sorted{a,b in
      if abs(a.boundingBox.midY-b.boundingBox.midY)>0.025{return a.boundingBox.midY>b.boundingBox.midY}
      return a.boundingBox.minX<b.boundingBox.minX
     }.prefix(40).compactMap{observation in
      let readings=observation.topCandidates(3)
      guard let top=readings.first else{return nil}
      let primary=PhotoProblem.normalize(top.string)
      var seen=Set([primary])
      let alternatives=readings.dropFirst().map{PhotoProblem.normalize($0.string)}.filter{!$0.isEmpty && seen.insert($0).inserted}
      return RecognizedLine(text:primary,confidence:top.confidence,alternatives:alternatives)
     }.filter{!$0.text.isEmpty}
    }catch{return []}
   }
   let lines=await withTaskCancellationHandler(operation:{await worker.value},onCancel:{worker.cancel()})
   guard !Task.isCancelled,requestID==id else{return}
   candidates=Array(lines.prefix(40));busy=false
   if candidates.count==1{recognized=candidates[0].text}
   status=candidates.isEmpty ? "No readable text. Enter a problem manually or try another image." : "Select a line and review it before solving."
  }
 }
}
private struct RecognizedLine:Sendable{
 let text:String
 let confidence:Float
 let alternatives:[String]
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
