import SwiftUI
import PencilKit
import UIKit

struct HandwritingView:View{
 @Environment(\.dismiss) private var dismiss
 @State private var drawing=PKDrawing()
 let completion:(UIImage)->Void
 var body:some View{
  NavigationStack{
   VStack(alignment:.leading,spacing:16){
    Text("Write one expression using your finger or Apple Pencil. Use a slash for fractions.").font(.subheadline).foregroundStyle(.secondary)
    WritingCanvas(drawing:$drawing)
     .frame(minHeight:260).clipShape(RoundedRectangle(cornerRadius:12))
     .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Color.secondary.opacity(0.3)))
     .accessibilityLabel("Handwriting canvas")
    Button("Recognize handwriting"){
     let bounds=drawing.bounds.insetBy(dx:-20,dy:-20)
     guard !drawing.strokes.isEmpty,!bounds.isEmpty,!bounds.isNull,bounds.width.isFinite,bounds.height.isFinite else{return}
     let scale=min(2,1800/max(bounds.width,bounds.height))
     guard scale>0 else{return}
     let ink=drawing.image(from:bounds,scale:scale)
     let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=true
     let size=CGSize(width:max(1,bounds.width*scale),height:max(1,bounds.height*scale))
     let image=UIGraphicsImageRenderer(size:size,format:format).image{context in
      UIColor.white.setFill();context.fill(CGRect(origin:.zero,size:size))
      ink.draw(in:CGRect(origin:.zero,size:size))
     }
     completion(image)
    }.buttonStyle(.borderedProminent).disabled(drawing.strokes.isEmpty)
    Text("Recognition is performed by Apple Vision; always review the detected equation.").font(.footnote).foregroundStyle(.secondary)
   }.padding().navigationTitle("Write Math").navigationBarTitleDisplayMode(.inline)
    .toolbar{
     ToolbarItem(placement:.cancellationAction){Button("Cancel"){dismiss()}}
     ToolbarItem(placement:.primaryAction){Button("Clear"){drawing=PKDrawing()}.disabled(drawing.strokes.isEmpty)}
    }
  }
 }
}
private struct WritingCanvas:UIViewRepresentable{
 @Binding var drawing:PKDrawing
 func makeCoordinator()->Coordinator{Coordinator(self)}
 func makeUIView(context:Context)->PKCanvasView{
  let canvas=PKCanvasView()
  canvas.backgroundColor = .white
  canvas.overrideUserInterfaceStyle = .light
  canvas.drawingPolicy = .anyInput
  canvas.tool=PKInkingTool(.pen,color:.black,width:5)
  canvas.isScrollEnabled=false
  canvas.delegate=context.coordinator
  return canvas
 }
 func updateUIView(_ canvas:PKCanvasView,context:Context){
  context.coordinator.parent=self
  if canvas.drawing != drawing{canvas.drawing=drawing}
 }
 final class Coordinator:NSObject,PKCanvasViewDelegate{
  var parent:WritingCanvas
  init(_ parent:WritingCanvas){self.parent=parent}
  func canvasViewDrawingDidChange(_ canvasView:PKCanvasView){if parent.drawing != canvasView.drawing{parent.drawing=canvasView.drawing}}
 }
}
