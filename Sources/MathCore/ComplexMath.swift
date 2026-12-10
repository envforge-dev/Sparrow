import Foundation

public enum ComplexMath {
 public enum Operation:String,CaseIterable {
  case add="Addition", subtract="Subtraction", multiply="Multiplication", divide="Division"
 }
 public static func solve(_ values:[Double],operation:Operation)throws->WorkedResult {
  guard values.count==4,values.allSatisfy({$0.isFinite}) else{throw MathError.invalid}
  let a=values[0],b=values[1],c=values[2],d=values[3]
  let real:Double,imag:Double,rule:String
  switch operation {
  case .add:
   real=a+c;imag=b+d;rule="Add real parts and imaginary parts separately."
  case .subtract:
   real=a-c;imag=b-d;rule="Subtract corresponding real and imaginary parts."
  case .multiply:
   real=a*c-b*d;imag=a*d+b*c;rule="Expand the product using i² = −1: real = ac−bd, imaginary = ad+bc."
  case .divide:
   let scale=max(abs(c),abs(d))
   guard scale>0 else{throw MathError.domain}
   let u=c/scale,v=d/scale,x=a/scale,y=b/scale
   let den=u*u+v*v
   real=(x*u+y*v)/den;imag=(y*u-x*v)/den
   rule="Multiply numerator and denominator by the conjugate of the divisor, scaling first to reduce overflow risk."
  }
  guard real.isFinite,imag.isFinite else{throw MathError.domain}
  let r=real==0 ? 0 : real
  let i=imag==0 ? 0 : imag
  let answer=Advanced.fmt(r)+(i<0 ? " − " : " + ")+Advanced.fmt(abs(i))+"i"
  return WorkedResult(answer:answer,steps:[rule,"Real component = \(Advanced.fmt(r)).","Imaginary component = \(Advanced.fmt(i))."])
 }
}
