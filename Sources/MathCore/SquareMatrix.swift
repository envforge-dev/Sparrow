import Foundation
public enum SquareMatrix {
 public static func solve(_ values:[Double])throws->WorkedResult {
  guard let n=(2...6).first(where:{$0*$0==values.count}),values.allSatisfy({$0.isFinite}) else{throw MathError.invalid}
  let scale=values.map{abs($0)}.max() ?? 0
  if scale==0{return WorkedResult(answer:"det = 0; no inverse",steps:["Every matrix entry is zero."])}
  var a=(0..<n).map{r in (0..<n).map{c in values[r*n+c]/scale}+(0..<n).map{c in r==c ? 1.0 : 0.0}}
  var det=1.0, steps=["Scale matrix by its largest absolute entry, then augment with the identity matrix."]
  for k in 0..<n {
   var pivot=k
   for r in k..<n where abs(a[r][k])>abs(a[pivot][k]){pivot=r}
   let p=a[pivot][k]
   guard abs(p)>1e-12 else {
    return WorkedResult(answer:"No reliable inverse",steps:steps+["A pivot is zero or numerically too small. The matrix may be singular or ill-conditioned."])
   }
   if pivot != k{a.swapAt(pivot,k);det = -det;steps.append("Swap rows \(pivot+1) and \(k+1).")}
   det *= p
   for c in 0..<(2*n){a[k][c]/=p}
   steps.append("Normalize row \(k+1), then eliminate column \(k+1) in all other rows.")
   for r in 0..<n where r != k {
    let factor=a[r][k]
    for c in 0..<(2*n){a[r][c]-=factor*a[k][c]}
   }
  }
  let inverse=(0..<n).map{r in (0..<n).map{c in a[r][n+c]/scale}}
  let determinant=det*pow(scale,Double(n))
  guard determinant.isFinite,determinant != 0,inverse.flatMap({$0}).allSatisfy({$0.isFinite}) else{throw MathError.domain}
  var residual=0.0
  for r in 0..<n {
   for c in 0..<n {
    var sum=0.0
    for k in 0..<n{sum+=values[r*n+k]*inverse[k][c]}
    guard sum.isFinite else{throw MathError.domain}
    residual=max(residual,abs(sum-(r==c ? 1 : 0)))
   }
  }
  guard residual<=1e-7 else{throw MathError.domain}
  let rows=inverse.map{row in "["+row.map{Advanced.fmt($0)}.joined(separator:", ")+"]"}.joined(separator:"\n")
  return WorkedResult(answer:"det ≈ \(Advanced.fmt(determinant))\nInverse ≈\n"+rows,steps:steps+["Undo scaling and verify that A × inverse is approximately the identity. Maximum absolute residual: \(Advanced.fmt(residual))."])
 }
}
