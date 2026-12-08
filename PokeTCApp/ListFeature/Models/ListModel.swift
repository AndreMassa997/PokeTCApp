//
//  ListModel.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 07/12/2026.
//

import Foundation

struct ListModel: Decodable {
    let count: Int
    let next: URL?
    let previous: URL?
    let results: [ResultModel]?
}

// MARK: - ResultModel
struct ResultModel: Decodable {
    let name: String?
    let url: URL?
}
