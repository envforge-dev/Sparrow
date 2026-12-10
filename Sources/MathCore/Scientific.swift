import Foundation

public enum Scientific {
 static func binary(_ name:String,_ a:Double,_ b:Double)throws->Double {
  guard a.isFinite,b.isFinite else{throw MathError.domain}
  let result:Double
  switch name {
  case "logbase":
   guard a>0,b>0,b != 1 else{throw MathError.domain}
   result=log(a)/log(b)
  case "mod":
   guard b != 0 else{throw MathError.domain}
   result=a.truncatingRemainder(dividingBy:b)
  case "gcd","lcm":
   let x=try integer(abs(a),max:1_000_000_000), y=try integer(abs(b),max:1_000_000_000)
   var p=x,q=y
   while q != 0{let r=p%q;p=q;q=r}
   result=name=="gcd" ? Double(p) : p==0 ? 0 : Double(x/p*y)
  case "ncr","npr":
   let n=try integer(a,max:1000), r=try integer(b,max:1000)
   guard r<=n else{throw MathError.domain}
   let k=name=="ncr" ? min(r,n-r) : r
   var v=1.0
   if k>0{
    for i in 1...k{
     v *= Double(n-i+1)
     if name=="ncr"{v/=Double(i)}
     guard v.isFinite else{throw MathError.domain}
    }
   }
   result=v
  default:throw MathError.invalid
  }
  guard result.isFinite else{throw MathError.domain}
  return result
 }
 private static func integer(_ x:Double,max:Int64)throws->Int64{
  guard x>=0,x<=Double(max),x.rounded()==x else{throw MathError.domain}
  return Int64(x)
 }
}
