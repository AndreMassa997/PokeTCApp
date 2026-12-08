//
//  PokeTCAppApp.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 07/12/2026.
//

import SwiftUI
import ComposableArchitecture

@main
struct PokeTCAppApp: App {
    var body: some Scene {
        WindowGroup {
            ListView(
                store: Store(
                    initialState: PokemonListFeature.State()
                ) {
                    PokemonListFeature()
                }
            )
        }
    }
}
