import Foundation

extension AgentNotificationAdapter {
    func readStdin() -> String {
        var lines: [String] = []
        while let line = readLine(strippingNewline: false) {
            lines.append(line)
        }
        return lines.joined()
    }

    func appendToFile(content: String, path: String) {
        let url = URL(fileURLWithPath: path)
        guard let data = content.data(using: .utf8) else { return }
        if FileManager.default.fileExists(atPath: path) {
            guard let handle = try? FileHandle(forWritingTo: url) else { return }
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }
}
