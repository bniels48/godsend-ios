import SwiftUI

@main
struct GODsendApp: App {
    @AppStorage(ServerStore.key) private var server = ""

    var body: some Scene {
        WindowGroup {
            Group {
                if let url = ServerStore.url(from: server) {
                    ConsoleView(url: url, onChangeServer: { server = "" })
                        .ignoresSafeArea(.container, edges: .bottom)
                        .id(url)
                } else {
                    ServerSetupView(server: $server)
                }
            }
            .background(Color("LaunchBackground").ignoresSafeArea())
            .preferredColorScheme(.dark)
        }
    }
}

/// The GODsend server address, kept in UserDefaults.
enum ServerStore {
    static let key = "serverAddress"

    /// Accepts "10.0.0.56", "10.0.0.56:8080" or a full http(s) URL and returns the web console URL.
    static func url(from text: String) -> URL? {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        if !value.lowercased().hasPrefix("http://") && !value.lowercased().hasPrefix("https://") {
            value = "http://" + value
        }
        guard var parts = URLComponents(string: value), let host = parts.host, !host.isEmpty else { return nil }
        if parts.path.isEmpty || parts.path == "/" { parts.path = "/ui/" }
        return parts.url
    }
}
