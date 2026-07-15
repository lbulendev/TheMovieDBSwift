//
//  TheMovieDBSwiftApp.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

@main
@MainActor
struct TheMovieDBSwiftApp: App {
    @State private var viewModel = MovieListViewModel(client: .live())
    @State private var isShowingSplash = true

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
