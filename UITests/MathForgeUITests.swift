import XCTest

final class MathForgeUITests:XCTestCase {
 override func setUpWithError()throws{continueAfterFailure=false}
 func testCalculatorAndHistory(){
  let app=XCUIApplication()
  app.launch()
  let scroll=app.scrollViews.firstMatch
  func key(_ name:String){
   let button=app.buttons["calculator.key."+name]
   XCTAssertTrue(button.waitForExistence(timeout:8),"Missing key \(name)")
   if !button.isHittable{scroll.swipeUp()}
   XCTAssertTrue(button.isHittable)
   button.tap()
  }
  key("AC");key("2");key("+");key("3");key("×");key("4");key("=")
  let result=app.staticTexts["calculator.result"]
  XCTAssertTrue(result.waitForExistence(timeout:8))
  XCTAssertEqual(result.label,"Result: 14")
  key("+");key("1");key("=")
  XCTAssertTrue(result.waitForExistence(timeout:8))
  XCTAssertEqual(result.label,"Result: 15")
  app.buttons["calculator.history"].tap()
  XCTAssertTrue(app.navigationBars["History"].waitForExistence(timeout:8))
  XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@", " = 15")).firstMatch.exists)
 }
 func testTabNavigation(){
  let app=XCUIApplication()
  app.launch()
  for (tab,title) in [("Solver","Solver"),("Scan","Scan Math"),("Graph","Graph"),("Learn","Learn")]{
   let button=app.tabBars.buttons[tab]
   XCTAssertTrue(button.waitForExistence(timeout:8))
   button.tap()
   XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout:8))
  }
 }
}
