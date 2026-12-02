import SwiftUI
import Combine
@preconcurrency import GameKit

@MainActor final class nZ:NSObject,ObservableObject {
 weak var owner:tZ?
 @Published var message=""
}
