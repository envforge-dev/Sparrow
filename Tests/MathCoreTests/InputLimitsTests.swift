import XCTest
@testable import MathCore
final class InputLimitsTests:XCTestCase{
 func testRejectOversizedOrMalformedExpressions(){
  let deep=String(repeating:"(",count:65)+"1"+String(repeating:")",count:65)
  for input in [String(repeating:"1",count:513),deep,"1\u{0000}+2","1\u{202E}+2","1\u{200B}+2",String(repeating:"\u{0301}",count:3000)]{
   XCTAssertThrowsError(try Engine.solve(input))
   XCTAssertThrowsError(try ExactFractions.solve(input))
   XCTAssertThrowsError(try PhotoProblem.solve(input))
   XCTAssertThrowsError(try ExpressionDerivative.solve(input))
  }
 }
 func testSupportedInput()throws{
  XCTAssertEqual(try Engine.solve("(2 + 3) × 4").value,20)
  XCTAssertEqual(try ExactFractions.solve("1 / 2 + 1 / 2").answer,"1")
  XCTAssertEqual(try PhotoProblem.solve("x²−5x+6=0").answer,"x = 3, 2")
  XCTAssertEqual(try InputLimits.numericList(" 1, -2, 3.5 ",maxValues:3),[1,-2,3.5])
 }
 func testNumericListLimits(){
  for s in ["","1,,2","1,2,3,4","NaN","Inf",String(repeating:"1,",count:140000)]{
   XCTAssertThrowsError(try InputLimits.numericList(s,maxValues:3))
  }
 }
}
