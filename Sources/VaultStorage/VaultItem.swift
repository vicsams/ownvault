import Foundation

public enum VaultCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case login
    case secureNote
    case card
    case apiKey

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .login: return "Inicios de sesión"
        case .secureNote: return "Notas seguras"
        case .card: return "Tarjetas"
        case .apiKey: return "Claves API / SSH"
        }
    }

    public var singularName: String {
        switch self {
        case .login: return "Inicio de sesión"
        case .secureNote: return "Nota segura"
        case .card: return "Tarjeta"
        case .apiKey: return "Clave API"
        }
    }

    public var symbolName: String {
        switch self {
        case .login: return "key.fill"
        case .secureNote: return "doc.text.fill"
        case .card: return "creditcard.fill"
        case .apiKey: return "terminal.fill"
        }
    }
}

/// Contenido sensible completo de un registro, siempre almacenado cifrado con AES-256-GCM.
public struct VaultItemPayload: Codable, Sendable, Equatable {
    public var title: String
    public var category: VaultCategory
    public var username: String
    public var password: String
    public var url: String
    public var notes: String
    public var totpSecret: String
    public var isFavorite: Bool
    public var tags: [String]

    public init(
        title: String = "",
        category: VaultCategory = .login,
        username: String = "",
        password: String = "",
        url: String = "",
        notes: String = "",
        totpSecret: String = "",
        isFavorite: Bool = false,
        tags: [String] = []
    ) {
        self.title = title
        self.category = category
        self.username = username
        self.password = password
        self.url = url
        self.notes = notes
        self.totpSecret = totpSecret
        self.isFavorite = isFavorite
        self.tags = tags
    }
}

public struct VaultRecord: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let createdAt: Date
    public var updatedAt: Date
    public var payload: VaultItemPayload

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        payload: VaultItemPayload
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.payload = payload
    }

    public var summary: VaultItemSummary {
        let subtitle: String
        if !payload.username.isEmpty {
            subtitle = payload.username
        } else if !payload.url.isEmpty {
            subtitle = payload.url
        } else {
            subtitle = payload.category.singularName
        }

        return VaultItemSummary(
            id: id,
            title: payload.title.isEmpty ? "Sin título" : payload.title,
            subtitle: subtitle,
            category: payload.category,
            isFavorite: payload.isFavorite,
            hasTOTP: !payload.totpSecret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            url: payload.url,
            updatedAt: updatedAt,
            tags: payload.tags
        )
    }
}

/// Vista ligera para listados y búsqueda que NO retiene contraseñas ni notas en texto plano en RAM.
public struct VaultItemSummary: Identifiable, Sendable, Equatable, Hashable {
    public let id: UUID
    public let title: String
    public let subtitle: String
    public let category: VaultCategory
    public let isFavorite: Bool
    public let hasTOTP: Bool
    public let url: String
    public let updatedAt: Date
    public let tags: [String]

    public var initials: String {
        let words = title
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .prefix(2)
        let joined = words.compactMap { $0.first.map(String.init) }.joined()
        if !joined.isEmpty {
            return joined.uppercased()
        }
        return String(title.prefix(2)).uppercased()
    }
}
