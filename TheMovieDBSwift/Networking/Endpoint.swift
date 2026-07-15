//
//  Endpoint.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// A single API request: a path relative to some base URL, plus query items and method.
struct Endpoint: Sendable {
    enum Method: String, Sendable {
        case get = "GET"
    }

    var path: String
    var queryItems: [URLQueryItem] = []
    var method: Method = .get
    var headers: [String: String] = [:]

    /// Convenience for an `Authorization: Bearer …` header.
    static func bearerHeader(token: String) -> [String: String] {
        ["Authorization": "Bearer \(token)"]
    }

    /// Convenience for an `accept: application/json` header.
    static func acceptJSONHeader() -> [String: String] {
        ["accept": "application/json"]
    }

    /// Resolves the endpoint against a base URL and builds the request.
    func urlRequest(baseURL: URL) throws -> URLRequest {
        var components = URLComponents(
            url: baseURL.appending(path: path),
            resolvingAgainstBaseURL: false
        )
        if !queryItems.isEmpty {
            components?.queryItems = queryItems
        }
        guard let url = components?.url else {
            throw NetworkError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        for (field, value) in headers {
            request.setValue(value, forHTTPHeaderField: field)
        }
        return request
    }
}
