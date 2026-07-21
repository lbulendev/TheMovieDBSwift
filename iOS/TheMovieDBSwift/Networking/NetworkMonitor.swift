//
//  NetworkMonitor.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation
import Network

/// Bridges NWPathMonitor into an AsyncStream so views can feed connectivity
/// into the view model with a plain `for await` — and tests can drive
/// `updateConnectivity(isOnline:)` directly without touching the network.
enum NetworkMonitor {
    static func connectivityUpdates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { path in
                continuation.yield(path.status == .satisfied)
            }
            continuation.onTermination = { _ in
                monitor.cancel()
            }
            monitor.start(queue: DispatchQueue(label: "NetworkMonitor"))
        }
    }
}
