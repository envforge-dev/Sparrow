import Foundation

public struct GraphSample: Sendable, Equatable {
 public let x:Double
 public let y:Double?
}
public enum GraphSampler {
 // The optional y value is an explicit break in the plotted curve.
 public static func sample(_ expression:String,degrees:Bool=false,lower:Double,upper:Double,count:Int=640,cancelled:()->Bool={false})throws->[GraphSample] {
  guard lower.isFinite,upper.isFinite,lower<upper,(upper-lower).isFinite,(2...2048).contains(count) else{throw MathError.invalid}
  let evaluator=try Engine.prepare(expression,degrees:degrees)
  var points:[GraphSample]=[]
  points.reserveCapacity(count)
  for i in 0..<count {
   if cancelled(){throw CancellationError()}
   let x=lower+(upper-lower)*Double(i)/Double(count-1)
   let y=try? evaluator.evaluate(x:x)
   points.append(GraphSample(x:x,y:y))
  }
  return points
 }
}
