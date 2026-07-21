//
//  TheMovieDBSwiftUITests.swift
//  TheMovieDBSwiftUITests
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import XCTest

/// End-to-end smoke: the app must launch to a working UI. This is the one
/// tier the unit suites can't cover — a broken storyboard reference, a
/// missing TMDBToken, or a crash in the App struct only surfaces here.
/// (UI automation stays on XCTest; Swift Testing does not drive XCUIApplication.)
final class TheMovieDBSwiftUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testTypingInSearchFieldStaysResponsive() throws {
        let app = XCUIApplication()
        app.launch()

        let searchField = app.textFields["Search movies"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 10))
        searchField.tap()
        searchField.typeText("batman")

        XCTAssertEqual(
            searchField.value as? String, "batman",
            "All typed characters should reach the search field"
        )
        // The UI must still respond after typing — prove it with a real
        // interaction: clearing the search resets the field to its placeholder.
        app.buttons["Clear search"].tap()
        XCTAssertEqual(
            searchField.value as? String, "Search movies",
            "Clear button should empty the field, leaving the placeholder"
        )
    }

    @MainActor
    func testLaunchReachesRootUI() throws {
        let app = XCUIApplication()
        app.launch()

        // The splash slides away within ~1.5s; the tab bar sits beneath it.
        XCTAssertTrue(
            app.tabBars.buttons["Movies"].waitForExistence(timeout: 10),
            "App should launch to the tab bar with a Movies tab"
        )
        XCTAssertTrue(
            app.tabBars.buttons["Favorites"].exists,
            "Favorites tab should be present"
        )
        XCTAssertTrue(
            app.textFields["Search movies"].waitForExistence(timeout: 5),
            "Search bar should be visible on the movie list"
        )
    }
}
