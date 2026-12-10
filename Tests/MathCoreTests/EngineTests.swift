import XCTest
@testable import MathCore
final class EngineTests: XCTestCase {
 func testPrecedence() throws {
  XCTAssertEqual(try Engine.solve("2+3*4").value, 14)
  XCTAssertEqual(try Engine.solve("2^3^2").value, 512)
  XCTAssertEqual(try Engine.solve("-2^2").value, -4)
  XCTAssertEqual(try Engine.solve("sin(30)", degrees: true).value, 0.5, accuracy: 1e-12)
  XCTAssertEqual(try Engine.solve("x^2", x: 3).value, 9)
 }
 func testScientificNotation() throws {
  XCTAssertEqual(try Engine.solve("1.25e+6").value,1250000)
  XCTAssertEqual(try Engine.solve("2e-3").value,0.002,accuracy:1e-12)
  XCTAssertThrowsError(try Engine.solve("2e+"))
 }
 func testErrors() {
  for s in ["1/0","sqrt(-1)","2+","(2","foo(1)"] { XCTAssertThrowsError(try Engine.solve(s)) }
 }
}
