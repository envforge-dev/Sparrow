import XCTest
@testable import MathCore
final class PhotoProblemTests:XCTestCase {
 func testNormalizationAndRouting()throws{
  XCTAssertEqual(PhotoProblem.normalize("  x² − 5x + 6 ＝ 0 "),"x^2 - 5x + 6 = 0")
  XCTAssertEqual(try PhotoProblem.solve("1/3+1/6=").answer,"1/2")
  XCTAssertEqual(try PhotoProblem.solve("0.1+0.2").answer,"3/10")
  XCTAssertEqual(try PhotoProblem.solve("x²−5x+6=0").answer,"x = 3, 2")
  XCTAssertEqual(try PhotoProblem.solve("sin(30)",degrees:true).answer,"0.5")
 }
 func testRejectUncertainOrMultipleProblems(){
  XCTAssertEqual(PhotoProblem.normalize("O + l"),"O + l")
  for text in ["2+2\n3+3","O+1","x=1=2","1/0","x="]{XCTAssertThrowsError(try PhotoProblem.solve(text))}
 }
}
