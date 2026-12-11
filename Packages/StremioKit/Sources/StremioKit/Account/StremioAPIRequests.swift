import Foundation

/// Request / response envelopes for the undocumented Stremio account API.
///
/// Shapes mirror open-source `stremio-core` (`src/types/api/request.rs` and
/// `response.rs`). The HTTP path is separate from the JSON `type` discriminator.
enum StremioAPIRequests {
    struct LoginBody: Encodable, Sendable {
        let type = "Login"
        let email: String
        let password: String
        let facebook: Bool

        init(email: String, password: String, facebook: Bool = false) {
            self.email = email
            self.password = password
            self.facebook = facebook
        }
    }

    struct LogoutBody: Encodable, Sendable {
        let type = "Logout"
        let authKey: String
    }

    struct AddonCollectionGetBody: Encodable, Sendable {
        let type = "AddonCollectionGet"
        let authKey: String
        let update: Bool
    }

    struct DatastoreGetBody: Encodable, Sendable {
        let authKey: String
        let collection: String
        let ids: [String]
        let all: Bool
    }

    struct DatastorePutBody: Encodable, Sendable {
        let authKey: String
        let collection: String
        let changes: [LibraryItem]
    }

    struct LoginWithTokenBody: Encodable, Sendable {
        let type = "LoginWithToken"
        let token: String
    }

    struct GetUserBody: Encodable, Sendable {
        let type = "GetUser"
        let authKey: String
    }

    struct AuthPayload: Decodable, Sendable {
        var authKey: String
        var user: StremioUser
    }

    struct UserPayload: Decodable, Sendable {
        var user: StremioUser
    }

    struct SuccessPayload: Decodable, Sendable {
        var success: Bool?
    }

    struct AddonCollectionPayload: Decodable, Sendable {
        var addons: [AddonDescriptor]

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            addons = try container.decodeLossyElements(AddonDescriptor.self, forKey: .addons)
        }

        private enum CodingKeys: String, CodingKey {
            case addons
        }
    }

    struct APIErrorBody: Decodable, Sendable {
        var message: String
        var code: Int?
    }

    struct ResultEnvelope<T: Decodable>: Decodable {
        let result: T
    }

    struct ErrorEnvelope: Decodable {
        let error: APIErrorBody
    }
}
