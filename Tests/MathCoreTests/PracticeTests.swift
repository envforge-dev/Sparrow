import XCTest
@testable import MathCore
final class PracticeTests:XCTestCase {
 func testQuestions() {
  let arithmetic=Practice.question(.arithmetic,a:3,b:4)
  XCTAssertTrue(arithmetic.accepts("11"))
  XCTAssertFalse(arithmetic.accepts("14"))
  XCTAssertFalse(arithmetic.accepts("invalid"))
  XCTAssertTrue(Practice.question(.linear,a:3,b:4).accepts("4"))
  XCTAssertTrue(Practice.question(.powers,a:3,b:4).accepts("13"))
 }
}
