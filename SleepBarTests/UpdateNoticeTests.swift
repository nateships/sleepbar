import XCTest
@testable import SleepBar

@MainActor
final class UpdateNoticeTests: XCTestCase {

    /// The delegate methods of Sparkle are optional. With a wrong name the code
    /// still builds, but Sparkle opens its window over the user's work again.
    func testImplementsTheSparkleDelegateMethods() {
        for name in [
            "supportsGentleScheduledUpdateReminders",
            "standardUserDriverShouldHandleShowingScheduledUpdate:andInImmediateFocus:",
            "standardUserDriverWillHandleShowingUpdate:forUpdate:state:",
            "standardUserDriverWillFinishUpdateSession"
        ] {
            XCTAssertTrue(UpdateNotice().responds(to: NSSelectorFromString(name)), name)
        }
    }

    func testEndOfTheUpdateSession_clearsTheNotice() {
        let notice = UpdateNotice()
        notice.availableVersion = "9.9.9"
        notice.standardUserDriverWillFinishUpdateSession()
        XCTAssertNil(notice.availableVersion)
    }
}
