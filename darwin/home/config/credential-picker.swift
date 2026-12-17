import AppKit
import CryptoKit
import LocalAuthentication

typealias DeviceKey = SecureEnclave.P256.KeyAgreement.PrivateKey
let home = FileManager.default.homeDirectoryForCurrentUser
let destination = home.appendingPathComponent(".credentials-v1.json")
enum Failure: Error { case invalidInput, verification, keyUnavailable, clipboard }

struct Entry: Codable {
    let path: [String]
    let encapsulatedKey: Data
    let ciphertext: Data

    // Bind each encrypted value to its full path, including the folder boundaries.
    static func info(_ path: [String]) throws -> Data {
        try JSONEncoder().encode(["credential-picker-v1"] + path)
    }

    init(path: [String], value: String, key: P256.KeyAgreement.PublicKey) throws {
        self.path = path
        var sender = try HPKE.Sender(recipientKey: key, ciphersuite: .P256_SHA256_AES_GCM_256,
                                     info: Self.info(path))
        encapsulatedKey = sender.encapsulatedKey
        ciphertext = try sender.seal(Data(value.utf8))
    }

    func open(using key: DeviceKey) throws -> Data {
        var recipient = try HPKE.Recipient(privateKey: key, ciphersuite: .P256_SHA256_AES_GCM_256,
                                           info: Self.info(path), encapsulatedKey: encapsulatedKey)
        return try recipient.open(ciphertext)
    }
}

struct Vault: Codable {
    let wrappedKey: Data
    let entries: [Entry]

    func key(_ context: LAContext) throws -> DeviceKey {
        try DeviceKey(dataRepresentation: wrappedKey, authenticationContext: context)
    }

    static func read(_ url: URL) throws -> Vault {
        let vault = try JSONDecoder().decode(Vault.self, from: Data(contentsOf: url))
        guard !vault.entries.isEmpty, vault.entries.allSatisfy({ !$0.path.isEmpty }) else {
            throw Failure.invalidInput
        }
        return vault
    }
}

func flatten(_ node: Any, path: [String] = []) throws -> [([String], String)] {
    if let value = node as? String, !path.isEmpty { return [(path, value)] }
    guard let folder = node as? [String: Any], !folder.isEmpty else { throw Failure.invalidInput }
    return try folder.keys.sorted().flatMap { try flatten(folder[$0] as Any, path: path + [$0]) }
}

// Import once. A cancelled prompt or failed comparison leaves the original intact.
func migrate() throws {
    let source = home.appendingPathComponent(".secrets.json")
    let attributes = try FileManager.default.attributesOfItem(atPath: source.path)
    guard attributes[.type] as? FileAttributeType == .typeRegular,
          !FileManager.default.fileExists(atPath: destination.path) else {
        throw Failure.invalidInput
    }
    let original = try Data(contentsOf: source)
    let values = try flatten(JSONSerialization.jsonObject(with: original))
    guard let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                                                       [.privateKeyUsage, .userPresence], nil) else {
        throw Failure.keyUnavailable
    }
    let deviceKey = try DeviceKey(accessControl: access)
    let entries = try values.map { try Entry(path: $0.0, value: $0.1, key: deviceKey.publicKey) }
    let vault = Vault(wrappedKey: deviceKey.dataRepresentation, entries: entries)
    let temporary = home.appendingPathComponent(".credentials-" + UUID().uuidString)
    try JSONEncoder().encode(vault).write(to: temporary, options: .withoutOverwriting)
    defer { try? FileManager.default.removeItem(at: temporary) }

    let file = try FileHandle(forWritingTo: temporary)
    try file.synchronize()
    try file.close()
    let stored = try Vault.read(temporary)
    let context = LAContext()
    context.localizedReason = "Verify the encrypted credential file before removing the plaintext original"
    defer { context.invalidate() }
    let key = try stored.key(context)
    guard stored.entries.count == values.count else { throw Failure.verification }
    for (entry, (path, value)) in zip(stored.entries, values) {
        guard entry.path == path, try entry.open(using: key) == Data(value.utf8) else {
            throw Failure.verification
        }
    }

    // Publish the exact verified bytes without replacing an existing vault.
    try FileManager.default.linkItem(at: temporary, to: destination)
    guard try Data(contentsOf: source) == original else { throw Failure.verification }
    try FileManager.default.removeItem(at: source)
    print("Verified \(values.count) encrypted values and removed the plaintext file.")
}

// Cache only the authentication context. Expiry never slides on subsequent copies.
struct Session {
    private var context: LAContext?
    private var expires = ContinuousClock.now

    mutating func copy(_ entry: Entry, from vault: Vault) throws {
        if ContinuousClock.now >= expires {
            context?.invalidate()
            context = nil
        }
        let auth = context ?? LAContext()
        auth.localizedReason = "Copy the selected credential"
        do {
            let bytes = try entry.open(using: vault.key(auth))
            if context == nil {
                context = auth
                expires = .now + .seconds(60)
                DispatchQueue.global().asyncAfter(deadline: .now() + 60) { [weak auth] in
                    auth?.invalidate()
                }
            }
            guard let text = String(data: bytes, encoding: .utf8) else { throw Failure.invalidInput }
            let item = NSPasteboardItem()
            item.setData(Data(), forType: .init("org.nspasteboard.ConcealedType"))
            guard item.setString(text, forType: .string) else { throw Failure.clipboard }
            let board = NSPasteboard.general
            board.prepareForNewContents(with: .currentHostOnly)
            guard board.writeObjects([item]) else { throw Failure.clipboard }
        } catch {
            auth.invalidate()
            context = nil
            throw error
        }
    }
}

func serve() throws {
    let vault = try Vault.read(destination)
    let paths = try JSONEncoder().encode(vault.entries.map(\.path))
    print(String(decoding: paths, as: UTF8.self))
    fflush(stdout)
    var session = Session()
    while let line = readLine() {
        autoreleasepool {
            do {
                guard let id = Int(line), (1...vault.entries.count).contains(id) else {
                    throw Failure.invalidInput
                }
                try session.copy(vault.entries[id - 1], from: vault)
                print("copied")
            } catch {
                print("failed")
            }
            fflush(stdout)
        }
    }
}

umask(0o077)
do {
    switch Array(CommandLine.arguments.dropFirst()) {
    case ["--migrate"]: try migrate()
    case []: try serve()
    default: throw Failure.invalidInput
    }
} catch {
    // Errors can contain file contents or account labels. Never forward them to Hammerspoon.
    fputs("Credential operation failed. Check the vault, authentication, and file permissions.\n", stderr)
    exit(1)
}
