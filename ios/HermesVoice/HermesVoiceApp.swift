import SwiftUI

@main
struct HermesVoiceApp: App {
    @StateObject private var assistant = Assistant.shared
    @StateObject private var settings = Settings.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(assistant)
                .environmentObject(settings)
                .environmentObject(assistant.transcriber)
                .onOpenURL { url in
                    // hermesvoice://listen also starts recording (handy for other shortcuts)
                    if url.host == "listen" { assistant.startListening() }
                }
        }
    }
}
