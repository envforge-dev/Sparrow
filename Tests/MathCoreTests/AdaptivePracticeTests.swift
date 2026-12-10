import XCTest
@testable import MathCore
final class AdaptivePracticeTests:XCTestCase{
 func testAdaptationAndPersistence(){
  var p=AdaptivePractice()
  p.record(topic:.arithmetic,correct:true,usedHint:false)
  XCTAssertEqual(p.stats(.arithmetic).level,1)
  p.record(topic:.arithmetic,correct:true,usedHint:false)
  XCTAssertEqual(p.stats(.arithmetic).level,2)
  p.record(topic:.arithmetic,correct:true,usedHint:true)
  XCTAssertEqual(p.stats(.arithmetic).streak,0)
  p.record(topic:.arithmetic,correct:false,usedHint:false)
  XCTAssertEqual(p.stats(.arithmetic).level,1)
  XCTAssertEqual(p.stats(.arithmetic).correct,3)
  XCTAssertEqual(p.stats(.arithmetic).attempts,4)
  XCTAssertEqual(p.stats(.fractions).attempts,0)
  XCTAssertEqual(AdaptivePractice.decode(p.encoded()).stats(.arithmetic),p.stats(.arithmetic))
  XCTAssertEqual(AdaptivePractice.decode("invalid").stats(.arithmetic).attempts,0)
 }
 func testHandwrittenNotation()throws{
  XCTAssertEqual(PhotoProblem.normalize("x¹²"),"x^(12)")
  XCTAssertEqual(PhotoProblem.normalize("2⁻³"),"2^(-3)")
  XCTAssertEqual(try PhotoProblem.solve("2¹⁰").answer,"1024")
  XCTAssertEqual(PhotoProblem.normalize("O + l"),"O + l")
 }
}
