//
//  NetworkService.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

enum NetworkError: Error {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int)
    case decodingFailed(any Error)
}

extension NetworkError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The request URL could not be built."
        case .invalidResponse:
            return "The server returned an unexpected response."
        case .httpError(let statusCode):
            return "The server responded with status code \(statusCode)."
        case .decodingFailed:
            return "The server response could not be read."
        }
    }
}

/// Fetches and decodes a value from an endpoint. Conformers must be Sendable
/// so clients built on top of them can hop executors freely.
protocol NetworkService: Sendable {
    func fetch<T: Decodable & Sendable>(_ endpoint: Endpoint) async throws -> T
}

/// The production implementation, backed by URLSession's async API.
struct URLSessionNetworkService: NetworkService {
    let baseURL: URL
    var session: URLSession = .shared

    func fetch<T: Decodable & Sendable>(_ endpoint: Endpoint) async throws -> T {
        let request = try endpoint.urlRequest(baseURL: baseURL)
        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw NetworkError.httpError(statusCode: httpResponse.statusCode)
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }
}
