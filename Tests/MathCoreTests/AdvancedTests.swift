import XCTest
@testable import MathCore
final class AdvancedTests: XCTestCase {
 func testQuadratic() throws {
  XCTAssertEqual(try Advanced.quadratic(1,-5,6).answer,"x = 3, 2")
  XCTAssertTrue(try Advanced.quadratic(1,0,1).answer.contains("i"))
  XCTAssertThrowsError(try Advanced.quadratic(0,1,2))
 }
 func testLinear() throws {
  XCTAssertEqual(try Advanced.linear(1,1,5,1,-1,1).answer,"x = 3, y = 2")
  XCTAssertThrowsError(try Advanced.linear(1,1,2,2,2,4))
 }
 func testMatrixAndStats() throws {
  XCTAssertTrue(try Advanced.matrix(1,2,3,4).answer.contains("det = -2"))
  XCTAssertTrue(try Advanced.statistics([1,2,3]).answer.contains("Mean 2; median 2"))
 }
 func testCalculus() throws {
  XCTAssertEqual(try Advanced.derivative("x^2",at:3).answer,"≈ 6")
  XCTAssertEqual(try Advanced.integral("x^2",from:0,to:3).answer,"≈ 9")
  XCTAssertThrowsError(try Advanced.derivative("abs(x)",at:0))
 }
}
