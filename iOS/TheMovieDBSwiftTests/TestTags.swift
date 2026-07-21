//
//  TestTags.swift
//  TheMovieDBSwiftTests
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Testing

// Tag taxonomy. Purpose tags say WHEN a test should run; area tags say WHAT
// it covers. Every test carries one purpose tag (via its suite) and one area
// tag, so test plans can filter either way — e.g. run .smoke on every build,
// the full set before merging.
extension Tag {
    // MARK: Purpose

    /// Critical-path checks: if any of these fail the build is not worth
    /// testing further. Fast, no edge cases.
    @Tag static var smoke: Self

    /// Contract checks on helpers and test data: header shapes, URL
    /// composition, fixture integrity. Failures here usually mean a test
    /// infrastructure problem rather than a product bug.
    @Tag static var sanity: Self

    /// Pinned edge cases and past defects that must never come back:
    /// lenient date decoding, integer vote_average, favorites persistence.
    @Tag static var regression: Self

    // MARK: Area

    @Tag static var decoding: Self
    @Tag static var networking: Self
    @Tag static var viewModel: Self
}
