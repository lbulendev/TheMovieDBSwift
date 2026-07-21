//
//  RootView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

struct RootView: View {
    let viewModel: MovieListViewModel

    var body: some View {
        TabView {
            MovieListView(viewModel: viewModel)
                .tabItem {
                    Label(String(localized: "movies_tab", defaultValue: "Movies"), systemImage: "film")
                }
            FavoritesView(viewModel: viewModel)
                .tabItem {
                    Label(String(localized: "favorites_title", defaultValue: "Favorites"), systemImage: "heart.fill")
                }
        }
    }
}

#if DEBUG
#Preview("iPhone") {
    RootView(viewModel: .preview())
}

#Preview("iPhone · Dark") {
    RootView(viewModel: .preview())
        .preferredColorScheme(.dark)
}

#Preview("iPhone · XL Type") {
    RootView(viewModel: .preview())
        .environment(\.dynamicTypeSize, .accessibility3)
}

// Same UI for now — pinned to an iPad so tablet-specific layout work
// has a canvas ready when it starts.
#Preview("iPad") {
    RootView(viewModel: .preview())
        .previewDevice(PreviewDevice(rawValue: "iPad Pro 13-inch (M4)"))
}
#endif
