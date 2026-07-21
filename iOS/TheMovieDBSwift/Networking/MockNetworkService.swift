//
//  MockNetworkService.swift
//  TheMovieDBSwift
//

import Foundation

#if DEBUG
/// A NetworkService for unit tests and previews: hands each request to a
/// closure that returns canned response data or throws, then decodes it
/// exactly like the production service would.
struct MockNetworkService: NetworkService {
    var respond: @Sendable (Endpoint) throws -> Data

    func fetch<T: Decodable & Sendable>(_ endpoint: Endpoint) async throws -> T {
        let data = try respond(endpoint)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }
}
#endif
