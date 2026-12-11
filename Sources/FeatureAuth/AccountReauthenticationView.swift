import SwiftUI
import CoreModels
import CoreUI
import FeatureAuthCore

public struct AccountReauthenticationView<ManagedSignIn: View>: View {
    @State private var model: AccountReauthenticationModel
    private let onCancel: () -> Void
    private let managedSignIn: (AccountReauthenticationModel) -> ManagedSignIn

    public init(
        model: AccountReauthenticationModel, onCancel: @escaping () -> Void,
        @ViewBuilder managedSignIn: @escaping (AccountReauthenticationModel) -> ManagedSignIn
    ) {
        _model = State(initialValue: model)
        self.onCancel = onCancel
        self.managedSignIn = managedSignIn
    }

    public var body: some View {
        Group {
            if let error = model.errorMessage {
                AccountRecoveryScreen(
                    provider: model.account.server.provider, name: model.account.userName,
                    message: error,
                    onRetry: { model.retry() },
                    onCancel: cancel
                )
            } else if model.needsProfilePIN {
                VStack(spacing: 16) {
                    Text("Profile PIN")
                    Button("Cancel", action: cancel)
                }
            } else {
                managedSignIn(model)
            }
        }
        .onDisappear { model.cancel() }
        .plozzDialogSurface()
        .onExitCommand(perform: cancel)
    }

    private func cancel() {
        model.cancel()
        onCancel()
    }
}