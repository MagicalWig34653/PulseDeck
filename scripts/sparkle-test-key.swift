// Throwaway Sparkle key for local update tests: writes the private key to <file>, prints the public key.
// Usage: swift scripts/sparkle-test-key.swift <file>
import CryptoKit
import Foundation

let key = Curve25519.Signing.PrivateKey()
try key.rawRepresentation.base64EncodedString()
    .write(toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
print(key.publicKey.rawRepresentation.base64EncodedString())
