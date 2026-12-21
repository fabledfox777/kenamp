import UIKit

/// First-run screen: asks for the KenAMP server address and stores it in
/// UserDefaults. Also used to change the address later. Nothing about the
/// server is baked into the app.
final class SetupViewController: UIViewController {

    static let defaultsKey = "kenampBaseURL"

    /// Called after a valid address has been saved.
    var onSave: (() -> Void)?

    private let textField = UITextField()
    private let messageLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let titleLabel = UILabel()
        titleLabel.text = "KenAMP"
        titleLabel.font = .preferredFont(forTextStyle: .largeTitle)
        titleLabel.textAlignment = .center

        let explainLabel = UILabel()
        explainLabel.text = "Enter the address of your KenAMP page, the same one you open in Safari. It is saved on this phone only."
        explainLabel.font = .preferredFont(forTextStyle: .body)
        explainLabel.numberOfLines = 0
        explainLabel.textAlignment = .center

        textField.placeholder = "http://your-pc-name:8081"
        textField.keyboardType = .URL
        textField.autocapitalizationType = .none
        textField.autocorrectionType = .no
        textField.borderStyle = .roundedRect
        textField.text = UserDefaults.standard.string(forKey: Self.defaultsKey)
        textField.clearButtonMode = .whileEditing

        messageLabel.font = .preferredFont(forTextStyle: .footnote)
        messageLabel.textColor = .systemRed
        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center

        let saveButton = UIButton(type: .system)
        saveButton.setTitle("Save and Open KenAMP", for: .normal)
        saveButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [titleLabel, explainLabel, textField, messageLabel, saveButton])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -24),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
            textField.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    @objc private func saveTapped() {
        guard let url = Self.normalizedURL(from: textField.text) else {
            messageLabel.text = "That does not look like a full address. It should start with http:// and include the port, like :8081 at the end."
            return
        }
        UserDefaults.standard.set(url.absoluteString, forKey: Self.defaultsKey)
        onSave?()
    }

    /// Accepts a typed address, adds http:// if the scheme is missing, and
    /// returns nil unless the result is a usable http or https URL.
    static func normalizedURL(from raw: String?) -> URL? {
        guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        if !text.contains("://") {
            text = "http://" + text
        }
        guard let url = URL(string: text),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else {
            return nil
        }
        return url
    }
}
