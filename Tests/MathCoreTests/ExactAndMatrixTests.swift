import XCTest
@testable import MathCore
final class ExactAndMatrixTests:XCTestCase {
 func testFractions()throws {
  XCTAssertEqual(try ExactFractions.solve("1/3+1/6").answer,"1/2")
  XCTAssertEqual(try ExactFractions.solve("0.1+0.2").answer,"3/10")
  XCTAssertEqual(try ExactFractions.solve("(-2/3)/(4/5)").answer,"-5/6")
  XCTAssertEqual(try ExactFractions.solve("1/(2+3)").answer,"1/5")
  XCTAssertEqual(try ExactFractions.solve("0/9").answer,"0")
  XCTAssertEqual(try ExactFractions.solve("1000000000/1000000000").answer,"1")
  for s in ["1/0","1 2","1..2","(1/2","1000000000*1000000000"]{XCTAssertThrowsError(try ExactFractions.solve(s))}
 }
 func testMatrix()throws {
  let r=try SquareMatrix.solve([1,2,3,4])
  XCTAssertTrue(r.answer.contains("det ≈ -2"))
  XCTAssertTrue(r.answer.contains("[-2, 1]"))
  let i=try SquareMatrix.solve([1,0,0,0,1,0,0,0,1])
  XCTAssertTrue(i.answer.contains("det ≈ 1"))
  XCTAssertTrue(i.answer.contains("[0, 1, 0]"))
  XCTAssertTrue(try SquareMatrix.solve([1,2,2,4]).answer.contains("No reliable inverse"))
  XCTAssertThrowsError(try SquareMatrix.solve([1,2,3]))
 }
}
