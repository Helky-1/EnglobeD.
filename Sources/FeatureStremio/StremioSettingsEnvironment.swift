import CoreModels
import SwiftUI

public extension EnvironmentValues {
    @Entry var accountAccessToken: (@MainActor (String) -> String?)?
    @Entry var onReconnectStremioAccount: (@MainActor (Account) -> Void)?
}
