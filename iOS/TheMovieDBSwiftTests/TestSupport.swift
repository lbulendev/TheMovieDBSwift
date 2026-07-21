//
//  TestSupport.swift
//  TheMovieDBSwiftTests
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation
@testable import TheMovieDBSwift

/// Minimal lock wrapper so test doubles can share mutable state across
/// Swift Testing's parallel execution without data races.
final class LockIsolated<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func withValue<T>(_ body: (inout Value) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}

/// Intercepts URLSession traffic so URLSessionNetworkService is exercised
/// end-to-end without touching the network. Responders are registered per
/// host, so every test gets its own isolated stub and suites can run in
/// parallel — no shared global, no .serialized requirement.
final class StubURLProtocol: URLProtocol {
    typealias Responder = @Sendable (URLRequest) throws -> (statusCode: Int, data: Data)

    private static let responders = LockIsolated<[String: Responder]>([:])

    static func register(host: String, _ responder: @escaping Responder) {
        responders.withValue { $0[host] = responder }
    }

    override class func canInit(with request: URLRequest) -> Bool {
        guard let host = request.url?.host() else { return false }
        return responders.withValue { $0[host] != nil }
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host(),
              let responder = Self.responders.withValue({ $0[host] }) else { return }
        do {
            let (statusCode, data) = try responder(request)
            let response = HTTPURLResponse(
                url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil
            )!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

/// A URLSessionNetworkService whose traffic is answered by `responder`,
/// isolated under its own fake host.
func makeStubbedService(host: String, responder: @escaping StubURLProtocol.Responder) -> URLSessionNetworkService {
    StubURLProtocol.register(host: host, responder)
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubURLProtocol.self]
    return URLSessionNetworkService(
        baseURL: URL(string: "https://\(host)/3")!,
        session: URLSession(configuration: configuration)
    )
}

/// A fresh, isolated defaults suite per call so favorites don't leak between
/// tests or into the simulator's standard defaults.
func makeIsolatedDefaults() -> UserDefaults {
    let suiteName = "TheMovieDBSwiftTests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

/// Routes each endpoint to a plausible canned response: discover for the
/// popular list, the mixed movie/TV fixture for multi search.
@Sendable func defaultTestResponder(_ endpoint: Endpoint) throws -> Data {
    endpoint.path == "search/multi"
        ? Data(TestFixtures.multiSearchResponse.utf8)
        : TestFixtures.discoverResponseData
}

@MainActor
func makeViewModel(
    defaults: UserDefaults? = nil,
    bannerDuration: Duration = .seconds(3),
    respond: @escaping @Sendable (Endpoint) throws -> Data = defaultTestResponder
) -> MovieListViewModel {
    MovieListViewModel(
        client: .test(respond: respond),
        defaults: defaults ?? makeIsolatedDefaults(),
        bannerDuration: bannerDuration
    )
}
