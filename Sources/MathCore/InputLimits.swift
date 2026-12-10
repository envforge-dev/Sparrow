import Foundation

/// Resource limits for local expression parsers. Reject; never silently truncate a problem.
public enum InputLimits {
 public static func validate(_ text:String,maxCharacters:Int=512)throws{
  guard (1...512).contains(maxCharacters),
        text.utf8.prefix(2049).count<=2048,
        text.prefix(maxCharacters+1).count<=maxCharacters else{throw MathError.invalid}
  var depth=0
  for scalar in text.unicodeScalars{
   let v=scalar.value
   // Allow ordinary whitespace, reject embedded controls and invisible direction marks.
   if (v<32 && v != 9 && v != 10 && v != 13) || (127...159).contains(v) || scalar.properties.generalCategory == .format{
    throw MathError.invalid
   }
   if v==40 || v==0xFF08{depth+=1;if depth>64{throw MathError.invalid}}
   if v==41 || v==0xFF09{depth-=1;if depth<0{throw MathError.invalid}}
  }
  guard depth==0 else{throw MathError.invalid}
 }
 public static func numericList(_ input:String,maxValues:Int=10000)throws->[Double]{
  guard (1...10000).contains(maxValues),input.utf8.prefix(262145).count<=262144 else{throw MathError.invalid}
  var values:[Double]=[]
  for part in input.split(separator:",",omittingEmptySubsequences:false){
   guard values.count<maxValues,part.utf8.count<=128,
    let value=Double(part.trimmingCharacters(in:.whitespacesAndNewlines)),value.isFinite else{throw MathError.invalid}
   values.append(value)
  }
  guard !values.isEmpty else{throw MathError.invalid}
  return values
 }
}
