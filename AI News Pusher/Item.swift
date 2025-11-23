//
//  Item.swift
//  AI News Pusher
//
//  Created by Hu on 2025/11/23.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
