import Foundation

public enum Numerical {
 public static func root(_ expression:String,lower:Double,upper:Double)throws->WorkedResult {
  guard lower.isFinite,upper.isFinite,lower<upper,(upper-lower).isFinite else{throw MathError.invalid}
  let evaluator=try Engine.prepare(expression)
  func evaluate(_ x:Double)throws->Double{try evaluator.evaluate(x:x)}
  var a=lower,b=upper,fa=try evaluate(a)
  let fb=try evaluate(b)
  func output(_ x:Double,_ y:Double,_ count:Int)->WorkedResult {
   WorkedResult(answer:"x ≈ \(Advanced.fmt(x))",steps:["Use bisection on [\(Advanced.fmt(lower)), \(Advanced.fmt(upper))].","Halve the sign-changing interval \(count) times.","Residual f(x) ≈ \(Advanced.fmt(y)). A continuous function is assumed."])
  }
  if fa==0{return output(a,fa,0)}
  if fb==0{return output(b,fb,0)}
  guard (fa<0) != (fb<0) else{throw MathError.invalid}
  for count in 1...128{
   let mid=a+(b-a)/2
   let fm=try evaluate(mid)
   if fm==0{return output(mid,fm,count)}
   if mid==a || mid==b || b-a<=1e-13*max(1,abs(mid)){
    // Reject apparent sign changes at poles; require a small actual residual.
    guard abs(fm)<=1e-8 else{throw MathError.domain}
    return output(mid,fm,count)
   }
   if (fa<0) != (fm<0){b=mid}else{a=mid;fa=fm}
  }
  throw MathError.domain
 }
 public static func secondDerivative(_ expression:String,at x:Double)throws->WorkedResult{
  guard x.isFinite else{throw MathError.invalid}
  let h=1e-3*max(1,abs(x))
  let evaluator=try Engine.prepare(expression)
  let middle=try evaluator.evaluate(x:x)
  func estimate(_ delta:Double)throws->Double{
   let left=try evaluator.evaluate(x:x-delta)
   let right=try evaluator.evaluate(x:x+delta)
   let v=((right-middle)-(middle-left))/delta/delta
   guard v.isFinite else{throw MathError.domain}
   return v
  }
  let coarse=try estimate(h),fine=try estimate(h/2)
  guard abs(fine-coarse)<=1e-3*max(1,abs(fine)) else{throw MathError.domain}
  let v=fine+(fine-coarse)/3
  guard v.isFinite else{throw MathError.domain}
  return WorkedResult(answer:"≈ \(Advanced.fmt(v))",steps:["Use the symmetric second difference [f(x+h)−2f(x)+f(x−h)]/h².","Compare two step sizes; reject estimates that fail the convergence check.","Apply Richardson extrapolation. This is a numerical estimate for smooth functions."])
 }
}
