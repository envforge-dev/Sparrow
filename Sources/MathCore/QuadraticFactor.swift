import Foundation

// Bounded integer coefficient factorization; never label irrational roots as exact factors.
public enum QuadraticFactor {
 public static func solve(_ input:String)throws->WorkedResult {
  let p=try Symbolic.coefficients(input)
  guard p.count==3,p[2] != 0,p.allSatisfy({$0.rounded()==$0 && abs($0)<=100_000}) else{throw MathError.invalid}
  let a=Int64(p[2]),b=Int64(p[1]),c=Int64(p[0])
  let d=b*b-4*a*c
  let steps=["Compute the integer discriminant D = b² − 4ac = \(d)."]
  guard d>=0 else{return WorkedResult(answer:"No real linear factors",steps:steps+["A negative discriminant means the roots are complex."])}
  let s=Int64(sqrt(Double(d)).rounded())
  guard s*s==d else{return WorkedResult(answer:"No rational linear factors",steps:steps+["The discriminant is not a perfect square; both roots are irrational."])}
  // Reduced root fractions n/q give primitive integer factors qx−n.
  let r1=reduce(-b+s,2*a),r2=reduce(-b-s,2*a)
  let lead=r1.1*r2.1
  guard lead != 0,a%lead==0 else{throw MathError.domain}
  let k=a/lead
  guard k*lead==a,k*(-r1.0*r2.1-r2.0*r1.1)==b,k*r1.0*r2.0==c else{throw MathError.domain}
  func factor(_ r:(Int64,Int64))->String {
   let x=r.1==1 ? "x" : "\(r.1)x"
   return "("+x+(r.0==0 ? "" : r.0>0 ? " - \(r.0)" : " + \(-r.0)")+")"
  }
  return WorkedResult(answer:(k==1 ? "" : k == -1 ? "-" : String(k))+factor(r1)+factor(r2),steps:steps+["D is a perfect square, √D = \(s).","Find reduced roots using (−b ± √D)/(2a).","Construct primitive integer factors and verify all three coefficients by multiplication."])
 }
 private static func reduce(_ n:Int64,_ d:Int64)->(Int64,Int64){
  var x=abs(n),y=abs(d)
  while y != 0{let r=x%y;x=y;y=r}
  let g=max(1,x),sign:Int64=d<0 ? -1 : 1
  return (n/g*sign,abs(d/g))
 }
}
