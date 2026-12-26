import Carbon

enum SecureInput {
    /// `true` when a password field or password manager has enabled Secure Event Input.
    static var isEnabled: Bool {
        IsSecureEventInputEnabled()
    }
}
