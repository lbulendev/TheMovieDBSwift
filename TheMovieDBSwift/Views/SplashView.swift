//
//  SplashView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

/// The in-app continuation of the launch screen. Renders the same centered
/// icon at 2/3 of screen width that LaunchScreen.storyboard shows, holds
/// briefly, then glides it off to the right and hands control to the app.
/// (The system launch screen itself is a static snapshot and cannot animate,
/// so the motion has to happen here, on a frame that matches it exactly.)
struct SplashView: View {
    let onFinished: () -> Void

    @State private var slideOffset: CGFloat = 0
    @State private var opacity: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color(.systemBackground)
                    .ignoresSafeArea()
                Image("LaunchIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: proxy.size.width * 2 / 3)
                    .offset(x: slideOffset)
                    .opacity(opacity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .task {
                // Hold the launch-screen frame briefly so the handoff reads
                // as one continuous moment, then move left to right.
                try? await Task.sleep(for: .milliseconds(400))
                if reduceMotion {
                    withAnimation(.easeOut(duration: 0.4)) {
                        opacity = 0
                    }
                } else {
                    withAnimation(.easeIn(duration: 0.6)) {
                        slideOffset = proxy.size.width
                    }
                }
                try? await Task.sleep(for: .milliseconds(650))
                onFinished()
            }
        }
    }
}

#if DEBUG
#Preview("Splash") {
    SplashView(onFinished: {})
}
#endif
