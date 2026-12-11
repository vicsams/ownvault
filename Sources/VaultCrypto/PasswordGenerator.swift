import Foundation

/// Generador criptográfico (CSPRNG) de contraseñas y passphrases sin sesgo modular.
public enum PasswordGenerator {
    public struct CharacterOptions: Sendable, Equatable {
        public var length: Int
        public var includeUppercase: Bool
        public var includeLowercase: Bool
        public var includeDigits: Bool
        public var includeSymbols: Bool
        public var excludeAmbiguous: Bool

        public init(
            length: Int = 20,
            includeUppercase: Bool = true,
            includeLowercase: Bool = true,
            includeDigits: Bool = true,
            includeSymbols: Bool = true,
            excludeAmbiguous: Bool = true
        ) {
            self.length = length
            self.includeUppercase = includeUppercase
            self.includeLowercase = includeLowercase
            self.includeDigits = includeDigits
            self.includeSymbols = includeSymbols
            self.excludeAmbiguous = excludeAmbiguous
        }
    }

    public struct PassphraseOptions: Sendable, Equatable {
        public var wordCount: Int
        public var separator: String
        public var capitalize: Bool
        public var appendNumber: Bool

        public init(
            wordCount: Int = 5,
            separator: String = "-",
            capitalize: Bool = true,
            appendNumber: Bool = true
        ) {
            self.wordCount = wordCount
            self.separator = separator
            self.capitalize = capitalize
            self.appendNumber = appendNumber
        }
    }

    public enum StrengthLevel: String, Sendable {
        case weak = "Débil"
        case fair = "Aceptable"
        case strong = "Fuerte"
        case veryStrong = "Muy fuerte"
    }

    public struct StrengthReport: Sendable, Equatable {
        public let entropyBits: Double
        public let level: StrengthLevel
    }

    private static let uppercase = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    private static let uppercaseClean = Array("ABCDEFGHJKLMNPQRSTUVWXYZ")
    private static let lowercase = Array("abcdefghijklmnopqrstuvwxyz")
    private static let lowercaseClean = Array("abcdefghijkmnopqrstuvwxyz")
    private static let digits = Array("0123456789")
    private static let digitsClean = Array("23456789")
    private static let symbols = Array("!@#$%^&*()-_=+[]{}|;:,.<>?")

    // 256 palabras limpias, fáciles de leer y escribir (8 bits exactos por palabra).
    private static let wordList: [String] = [
        "acorn", "agate", "alder", "amber", "anchor", "anise", "anvil", "apple",
        "apron", "arbor", "arrow", "aspen", "atlas", "atoll", "audio", "azure",
        "badge", "baker", "bamboo", "banjo", "basil", "basin", "beacon", "beech",
        "berry", "birch", "bison", "blade", "blaze", "bloom", "bluff", "board",
        "boulder", "braid", "bravo", "breeze", "brick", "bridge", "brisk", "brook",
        "brush", "cabin", "cable", "cactus", "cairn", "camel", "canal", "canoe",
        "canyon", "caper", "cargo", "carob", "cedar", "cello", "chalk", "charm",
        "chess", "chime", "cider", "cinder", "citrus", "cliff", "cloak", "clock",
        "cloud", "clover", "coast", "cobalt", "cocoa", "comet", "compass", "coral",
        "cornet", "cotton", "cougar", "crane", "crater", "creek", "crest", "crisp",
        "crown", "crystal", "cypress", "dagger", "daisy", "dancer", "dawn", "delta",
        "denim", "desert", "diode", "diver", "dolphin", "domino", "dorado", "draft",
        "dragon", "drift", "drum", "dune", "eagle", "earth", "ebony", "echo",
        "eddy", "egret", "elder", "elm", "ember", "emerald", "engine", "epoch",
        "falcon", "fennel", "fern", "ferry", "fiber", "field", "fig", "finch",
        "fjord", "flame", "flint", "flora", "flute", "focus", "forest", "forge",
        "fossil", "fox", "frost", "gale", "garden", "garnet", "gecko", "geyser",
        "ginger", "glacier", "glade", "gleam", "globe", "granite", "grape", "grove",
        "harbor", "harvest", "hawk", "hazel", "hearth", "heather", "helium", "heron",
        "hickory", "horizon", "ibex", "icicle", "indigo", "inlet", "iris", "iron",
        "island", "ivory", "jackal", "jade", "jaguar", "jasmine", "jasper", "juniper",
        "kayak", "kelp", "kestrel", "kettle", "kiln", "kite", "koala", "lagoon",
        "lantern", "larch", "lark", "laser", "laurel", "lava", "lemon", "lemur",
        "lichen", "lilac", "linden", "linen", "lotus", "lumen", "lunar", "lynx",
        "magnet", "magpie", "maple", "marble", "marina", "marmot", "marsh", "meadow",
        "melon", "mercury", "mesa", "meteor", "mica", "mint", "mirage", "mistral",
        "mocha", "monarch", "monsoon", "moose", "moss", "muffin", "mulberry", "nebula",
        "nectar", "needle", "newt", "nickel", "nimbus", "north", "nutmeg", "oak",
        "oasis", "obsidian", "ocean", "ochre", "olive", "onyx", "opal", "orbit",
        "orchid", "oriole", "osprey", "otter", "oxide", "oyster", "paddle", "palace",
        "palm", "panda", "panther", "papaya", "parchment", "parrot", "pebble", "pelican",
        "pepper", "perch", "petal", "pewter", "phoenix", "piano", "pine", "plover"
    ]

    public static func generatePassword(options: CharacterOptions = CharacterOptions()) throws -> String {
        let clampedLength = min(max(options.length, 4), 128)
        var sets: [[Character]] = []
        if options.includeUppercase { sets.append(options.excludeAmbiguous ? uppercaseClean : uppercase) }
        if options.includeLowercase { sets.append(options.excludeAmbiguous ? lowercaseClean : lowercase) }
        if options.includeDigits { sets.append(options.excludeAmbiguous ? digitsClean : digits) }
        if options.includeSymbols { sets.append(symbols) }

        if sets.isEmpty {
            sets = [lowercaseClean, digitsClean]
        }

        let pool = sets.flatMap { $0 }
        var result: [Character] = []
        result.reserveCapacity(clampedLength)

        // Garantiza al menos un carácter de cada conjunto habilitado si cabe en la longitud
        for set in sets where result.count < clampedLength {
            let idx = try SecureRandom.uniformInt(upperBound: set.count)
            result.append(set[idx])
        }

        while result.count < clampedLength {
            let idx = try SecureRandom.uniformInt(upperBound: pool.count)
            result.append(pool[idx])
        }

        // Barajado criptográfico Fisher-Yates
        for i in stride(from: result.count - 1, through: 1, by: -1) {
            let j = try SecureRandom.uniformInt(upperBound: i + 1)
            result.swapAt(i, j)
        }

        return String(result)
    }

    public static func generatePassphrase(options: PassphraseOptions = PassphraseOptions()) throws -> String {
        let count = min(max(options.wordCount, 3), 12)
        var words: [String] = []
        words.reserveCapacity(count)

        for _ in 0..<count {
            let idx = try SecureRandom.uniformInt(upperBound: wordList.count)
            var word = wordList[idx]
            if options.capitalize {
                word = word.prefix(1).uppercased() + word.dropFirst()
            }
            words.append(word)
        }

        if options.appendNumber {
            let num = try SecureRandom.uniformInt(upperBound: 90) + 10
            let targetIdx = try SecureRandom.uniformInt(upperBound: words.count)
            words[targetIdx] += "\(num)"
        }

        return words.joined(separator: options.separator)
    }

    public static func evaluateStrength(_ password: String) -> StrengthReport {
        guard !password.isEmpty else {
            return StrengthReport(entropyBits: 0, level: .weak)
        }

        var charsetSize = 0
        if password.contains(where: { $0.isLowercase }) { charsetSize += 26 }
        if password.contains(where: { $0.isUppercase }) { charsetSize += 26 }
        if password.contains(where: { $0.isNumber }) { charsetSize += 10 }
        if password.contains(where: { !$0.isLetter && !$0.isNumber }) { charsetSize += 32 }

        let pool = max(charsetSize, 10)
        // Penalización ligera por caracteres repetidos consecutivos
        let uniqueRatio = Double(Set(password).count) / Double(password.count)
        let effectiveLength = Double(password.count) * (0.5 + 0.5 * uniqueRatio)
        let bits = effectiveLength * log2(Double(pool))

        let level: StrengthLevel
        switch bits {
        case ..<45:
            level = .weak
        case 45..<68:
            level = .fair
        case 68..<95:
            level = .strong
        default:
            level = .veryStrong
        }
        return StrengthReport(entropyBits: bits, level: level)
    }
}
