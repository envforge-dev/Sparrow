import SwiftUI
struct GraphView: View {
 @State private var expression = "x^2"
 @State private var scale = 30.0
 @State private var centerX = 0.0
 @State private var centerY = 0.0
 @State private var degrees = false
 @State private var probe = 0.0
 @State private var dragOrigin: CGPoint?
 @State private var zoomOrigin: Double?
 var body: some View {
  NavigationStack {
   ScrollView {
    VStack(alignment:.leading,spacing:16) {
     TextField("f(x)",text:$expression).font(.title2.monospaced()).textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
     Canvas { context,size in
      let cx = Double(size.width)/2-centerX*scale, cy = Double(size.height)/2+centerY*scale
      var grid = Path(), axes = Path()
      let spacing = scale < 20 ? scale*5 : scale
      let gx = cx.truncatingRemainder(dividingBy:spacing), gy = cy.truncatingRemainder(dividingBy:spacing)
      for x in stride(from:gx,through:Double(size.width),by:spacing) { grid.move(to:CGPoint(x:x,y:0)); grid.addLine(to:CGPoint(x:x,y:Double(size.height))) }
      for y in stride(from:gy,through:Double(size.height),by:spacing) { grid.move(to:CGPoint(x:0,y:y)); grid.addLine(to:CGPoint(x:Double(size.width),y:y)) }
      context.stroke(grid,with:.color(.secondary.opacity(0.15)),lineWidth:0.5)
      axes.move(to:CGPoint(x:0,y:cy)); axes.addLine(to:CGPoint(x:Double(size.width),y:cy))
      axes.move(to:CGPoint(x:cx,y:0)); axes.addLine(to:CGPoint(x:cx,y:Double(size.height)))
      context.stroke(axes,with:.color(.secondary))
      var curve = Path(); var last:CGPoint?
      for pixel in 0..<max(0,Int(size.width)) {
       let x = (Double(pixel)-cx)/scale
       guard let y = try? Engine.solve(expression,degrees:degrees,x:x).value,abs(y)<1e8 else { last = nil; continue }
       let p = CGPoint(x:Double(pixel),y:cy-y*scale)
       if let last = last,abs(last.y-p.y)<size.height { curve.addLine(to:p) } else { curve.move(to:p) }
       last = p
      }
      context.stroke(curve,with:.color(Color.accentColor),lineWidth:2.5)
      if let y = try? Engine.solve(expression,degrees:degrees,x:probe).value,abs(y)<1e8 {
       let p = CGPoint(x:cx+probe*scale,y:cy-y*scale)
       context.fill(Path(ellipseIn:CGRect(x:p.x-5,y:p.y-5,width:10,height:10)),with:.color(Color.accentColor))
      }
     }.frame(height:320).background(.thinMaterial,in:RoundedRectangle(cornerRadius:20)).clipShape(RoundedRectangle(cornerRadius:20))
      .gesture(DragGesture().onChanged{ value in
       if dragOrigin == nil { dragOrigin = CGPoint(x:centerX,y:centerY) }
       if let origin = dragOrigin { centerX = min(1e6,max(-1e6,Double(origin.x)-Double(value.translation.width)/scale)); centerY = min(1e6,max(-1e6,Double(origin.y)+Double(value.translation.height)/scale)) }
      }.onEnded{ _ in dragOrigin = nil })
      .simultaneousGesture(MagnificationGesture().onChanged{ value in
       if zoomOrigin == nil { zoomOrigin = scale }
       scale = min(200,max(5,(zoomOrigin ?? scale)*Double(value)))
      }.onEnded{ _ in zoomOrigin = nil })
      .accessibilityLabel("Function graph; use zoom slider and value inspector below")
     HStack { Text("Zoom"); Slider(value:$scale,in:5...200); Button("Reset"){scale=30;centerX=0;centerY=0;probe=0} }
     Toggle("Degrees",isOn:$degrees)
     Text("Value inspector").font(.headline)
     Slider(value:$probe,in:-10...10,step:0.1)
     Text("x = "+String(format:"%.2f",probe)).monospacedDigit()
     if let y = try? Engine.solve(expression,degrees:degrees,x:probe).value { Text("f(x) = "+String(format:"%.8g",y)).font(.title2.monospaced()) }
     else { Text("Undefined or unsupported expression at this point").foregroundStyle(.secondary) }
     Text("Drag to pan · Pinch to zoom. Sampled real-valued graph; discontinuities may be missed.").font(.caption).foregroundStyle(.secondary)
    }.padding()
   }.navigationTitle("Graph")
  }
 }
}
