//
//  CardreaderApp.swift
//  Cardreader
//
//  Created by леша on 15.05.2026.
//

import SwiftUI

@main
struct CardreaderApp: App {
    @State private var store = WordStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
