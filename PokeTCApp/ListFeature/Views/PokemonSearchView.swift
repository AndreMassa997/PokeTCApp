//
//  SearchBarView.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 21/12/2026.
//

import SwiftUI
import ComposableArchitecture

struct PokemonSearchView: View {
    @Bindable var store: StoreOf<PokemonSearchFeature>

    var body: some View {
        TextField("Search name or id", text: $store.query)
            .padding(.horizontal, 40)
            .frame(height: 45)
            .background(Color(#colorLiteral(red: 0.9294475317, green: 0.9239223003, blue: 0.9336946607, alpha: 1)))
            .clipped()
            .cornerRadius(22)
            .overlay(
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 16)
                    if !store.query.isEmpty {
                        Button {
                            store.send(.clear)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                                .frame(width: 30,
                                       height: 30, alignment: .trailing)
                                .padding(.trailing, 16)
                        }
                    }
                }
            )
    }
}
