import SwiftUI

struct GraphView: View {
 @State private var expression="x^2"
 @State private var scale=30.0
 @State private var centerX=0.0
 @State private var centerY=0.0
 @State private var degrees=false
 @State private var probe=0.0
 @State private var dragOrigin:CGPoint?
 @State private var zoomOrigin:Double?
 @State private var samples:[GraphSample]=[]
 @State private var sampledExpression=""
 @State private var sampledDegrees=false
 @State private var sampling=false
 @State private var failure=""
 private struct Request:Equatable,Sendable{
  let expression:String
  let degrees:Bool
  let lower:Double
  let upper:Double
  let count:Int
 }
 var body:some View {
  NavigationStack {
   ScrollView {
    VStack(alignment:.leading,spacing:16){
     TextField("f(x)",text:$expression).font(.title2.monospaced()).textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
     GeometryReader { geometry in
      let width=max(1,Double(geometry.size.width))
      let request=Request(expression:expression,degrees:degrees,lower:centerX-width/(2*scale),upper:centerX+width/(2*scale),count:min(1200,max(160,Int(width*2))))
      Canvas { context,size in
       let cx=Double(size.width)/2-centerX*scale,cy=Double(size.height)/2+centerY*scale
       var grid=Path(),axes=Path()
       let spacing=scale<20 ? scale*5 : scale
       let gx=cx.truncatingRemainder(dividingBy:spacing),gy=cy.truncatingRemainder(dividingBy:spacing)
       for x in stride(from:gx,through:Double(size.width),by:spacing){grid.move(to:CGPoint(x:x,y:0));grid.addLine(to:CGPoint(x:x,y:Double(size.height)))}
       for y in stride(from:gy,through:Double(size.height),by:spacing){grid.move(to:CGPoint(x:0,y:y));grid.addLine(to:CGPoint(x:Double(size.width),y:y))}
       context.stroke(grid,with:.color(.secondary.opacity(0.15)),lineWidth:0.5)
       axes.move(to:CGPoint(x:0,y:cy));axes.addLine(to:CGPoint(x:Double(size.width),y:cy))
       axes.move(to:CGPoint(x:cx,y:0));axes.addLine(to:CGPoint(x:cx,y:Double(size.height)))
       context.stroke(axes,with:.color(.secondary))
       if sampledExpression==expression,sampledDegrees==degrees{
        var curve=Path();var previous:CGPoint?
        for sample in samples{
         guard let y=sample.y,abs(y)<1e8 else{previous=nil;continue}
         let p=CGPoint(x:cx+sample.x*scale,y:cy-y*scale)
         if let last=previous,abs(last.y-p.y)<size.height{curve.addLine(to:p)}else{curve.move(to:p)}
         previous=p
        }
        context.stroke(curve,with:.color(Color.accentColor),lineWidth:2.5)
       }
       if let y=probeValue,abs(y)<1e8{
        let p=CGPoint(x:cx+probe*scale,y:cy-y*scale)
        context.fill(Path(ellipseIn:CGRect(x:p.x-5,y:p.y-5,width:10,height:10)),with:.color(Color.accentColor))
       }
      }.background(.thinMaterial,in:RoundedRectangle(cornerRadius:20)).clipShape(RoundedRectangle(cornerRadius:20))
       .task(id:request){await resample(request)}
       .gesture(DragGesture().onChanged{value in
        if dragOrigin==nil{dragOrigin=CGPoint(x:centerX,y:centerY)}
        if let origin=dragOrigin{centerX=min(1e6,max(-1e6,Double(origin.x)-Double(value.translation.width)/scale));centerY=min(1e6,max(-1e6,Double(origin.y)+Double(value.translation.height)/scale))}
       }.onEnded{_ in dragOrigin=nil})
       .simultaneousGesture(MagnificationGesture().onChanged{value in
        if zoomOrigin==nil{zoomOrigin=scale}
        scale=min(200,max(5,(zoomOrigin ?? scale)*Double(value)))
       }.onEnded{_ in zoomOrigin=nil})
       .accessibilityLabel("Function graph; use zoom slider and value inspector below")
     }.frame(height:320)
     if sampling{HStack{ProgressView();Text("Updating graph").font(.caption).foregroundStyle(.secondary)}}
     if !failure.isEmpty{Text(failure).font(.caption).foregroundStyle(.secondary)}
     HStack{Text("Zoom");Slider(value:$scale,in:5...200).accessibilityLabel("Graph zoom").accessibilityValue(String(format:"%.0f",scale));Button("Reset"){scale=30;centerX=0;centerY=0;probe=0}}
     DisclosureGroup("Graph navigation"){
      HStack{
       Button{pan(dx:-1,dy:0)}label:{Label("Left",systemImage:"arrow.left")}
       Spacer()
       Button{pan(dx:1,dy:0)}label:{Label("Right",systemImage:"arrow.right")}
      }.buttonStyle(.bordered)
      HStack{
       Button{pan(dx:0,dy:1)}label:{Label("Up",systemImage:"arrow.up")}
       Spacer()
       Button{pan(dx:0,dy:-1)}label:{Label("Down",systemImage:"arrow.down")}
      }.buttonStyle(.bordered)
      Text("Center: "+String(format:"%.2f, %.2f",centerX,centerY)).font(.caption).monospacedDigit()
     }
     Toggle("Degrees",isOn:$degrees)
     Text("Value inspector").font(.headline)
     Slider(value:$probe,in:-10...10,step:0.1).accessibilityLabel("Graph inspection x coordinate").accessibilityValue(String(format:"%.2f",probe))
     Text("x = "+String(format:"%.2f",probe)).monospacedDigit()
     if let y=probeValue{Text("f(x) = "+String(format:"%.8g",y)).font(.title2.monospaced())}
     else{Text("Undefined or unsupported expression at this point").foregroundStyle(.secondary)}
     Text("Drag to pan · Pinch to zoom. Sampled real-valued graph; discontinuities may be missed.").font(.caption).foregroundStyle(.secondary)
    }.padding()
   }.navigationTitle("Graph")
  }
 }
 private func pan(dx:Double,dy:Double){centerX=min(1e6,max(-1e6,centerX+dx*100/scale));centerY=min(1e6,max(-1e6,centerY+dy*100/scale))}
 private var probeValue:Double?{try? Engine.prepare(expression,degrees:degrees).evaluate(x:probe)}
 @MainActor private func resample(_ request:Request)async{
  sampling=true;failure=""
  do {
   // Debounce rapid edits and viewport changes before launching CPU work.
   try await Task.sleep(nanoseconds:35_000_000)
   let worker=Task.detached(priority:.userInitiated){
    try GraphSampler.sample(request.expression,degrees:request.degrees,lower:request.lower,upper:request.upper,count:request.count,cancelled:{Task.isCancelled})
   }
   let points=try await withTaskCancellationHandler(operation:{try await worker.value},onCancel:{worker.cancel()})
   guard !Task.isCancelled else{return}
   samples=points;sampledExpression=request.expression;sampledDegrees=request.degrees;sampling=false
   if !points.contains(where:{$0.y != nil}){failure="No defined values in this viewport, or unsupported expression."}
  }catch{
   guard !Task.isCancelled else{return}
   samples=[];sampling=false;failure=error.localizedDescription
  }
 }
}
