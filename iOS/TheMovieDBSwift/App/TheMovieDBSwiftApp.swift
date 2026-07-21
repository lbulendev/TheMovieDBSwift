//
//  TheMovieDBSwiftApp.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import AppIntents
import SwiftUI

@main
@MainActor
struct TheMovieDBSwiftApp: App {
    @State private var viewModel: MovieListViewModel
    @State private var isShowingSplash = true

    init() {
        let viewModel = MovieListViewModel(client: .live())
        _viewModel = State(initialValue: viewModel)
        // Lets OpenSearchIntent drive the same view model the UI observes,
        // so Siri/Shortcuts searches open the app already showing results.
        AppDependencyManager.shared.add(dependency: viewModel)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView(viewModel: viewModel)
                if isShowingSplash {
                    SplashView {
                        withAnimation(.easeOut(duration: 0.3)) {
                            isShowingSplash = false
                        }
                    }
                    .zIndex(1)
                    .transition(.opacity)
                }
            }
        }
    }
}
