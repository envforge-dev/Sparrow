import Foundation

public enum Probability {
 public static func binomial(_ trials:Double,_ successes:Double,_ p:Double)throws->WorkedResult{
  guard trials.isFinite,successes.isFinite,p.isFinite,trials>=0,trials<=100_000,successes>=0,successes<=trials,trials.rounded()==trials,successes.rounded()==successes,p>=0,p<=1 else{throw MathError.domain}
  let n=Int(trials),k=Int(successes)
  let mass:Double
  if p==0{mass=k==0 ? 1 : 0}
  else if p==1{mass=k==n ? 1 : 0}
  else{
   let r=min(k,n-k)
   var logChoose=0.0
   if r>0{for i in 1...r{logChoose += log(Double(n-r+i))-log(Double(i))}}
   mass=min(1,exp(logChoose+Double(k)*log(p)+Double(n-k)*log1p(-p)))
  }
  guard mass.isFinite else{throw MathError.domain}
  return WorkedResult(answer:"P(X = \(k)) ≈ \(Advanced.fmt(mass))",steps:["Use the binomial model with n = \(n), k = \(k), p = \(Advanced.fmt(p)).","P(X = k) = C(n,k) p^k (1−p)^(n−k).","Evaluate in log space to reduce overflow; extremely small probabilities may round to zero."])
 }
 public static func normal(_ mean:Double,_ sigma:Double,_ x:Double)throws->WorkedResult{
  guard mean.isFinite,sigma.isFinite,x.isFinite,sigma>0 else{throw MathError.domain}
  let z=(x-mean)/sigma
  guard z.isFinite else{throw MathError.domain}
  let lower=0.5*erfc(-z/sqrt(2.0)),upper=0.5*erfc(z/sqrt(2.0))
  return WorkedResult(answer:"z ≈ \(Advanced.fmt(z))\nP(X ≤ x) ≈ \(Advanced.fmt(lower))\nP(X > x) ≈ \(Advanced.fmt(upper))",steps:["Standardize: z = (x−μ)/σ.","Evaluate the normal cumulative distribution using the complementary error function.","The upper tail is evaluated separately to avoid subtractive cancellation."])
 }
}
