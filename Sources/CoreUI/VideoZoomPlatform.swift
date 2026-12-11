#if canImport(UIKit)
import CoreModels
import UIKit

public extension VideoZoomDefaults.Platform {
    @MainActor static var current: Self {
        .television
    }
}
#endif
