import Darwin
import Foundation

final class AgentSocketServer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "browsify.agent.socket")
    private var listenFD: Int32 = -1
    private var listenSource: DispatchSourceRead?
    private var clients: [Int32: Client] = [:]
    private var socketPath: String?
    private var onClientsChanged: (@MainActor (Int) -> Void)?

    private struct Client {
        var source: DispatchSourceRead
        var buffer: Data
    }

    func start(
        path: String,
        handle: @escaping @Sendable (String) async -> String,
        onClientsChanged: @escaping @MainActor (Int) -> Void
    ) throws {
        try stop()
        socketPath = path
        self.onClientsChanged = onClientsChanged
        unlink(path)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        listenFD = fd

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        guard path.utf8.count + 1 <= MemoryLayout.size(ofValue: addr.sun_path) else {
            Darwin.close(fd)
            throw POSIXError(.ENAMETOOLONG)
        }
        withUnsafeMutablePointer(to: &addr.sun_path) { tuplePointer in
            let dest = UnsafeMutableRawPointer(tuplePointer)
            path.withCString { cString in
                dest.copyMemory(from: cString, byteCount: strlen(cString) + 1)
            }
        }

        let bindResult = withUnsafePointer(to: &addr) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                Darwin.bind(fd, sockaddrPointer, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bindResult == 0 else {
            Darwin.close(fd)
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        guard Darwin.listen(fd, 8) == 0 else {
            Darwin.close(fd)
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in
            self?.acceptClient(handle: handle, onClientsChanged: onClientsChanged)
        }
        source.setCancelHandler { [weak self] in
            if let self, self.listenFD >= 0 {
                Darwin.close(self.listenFD)
                self.listenFD = -1
            }
        }
        listenSource = source
        source.resume()
    }

    func stop() throws {
        listenSource?.cancel()
        listenSource = nil
        for (fd, client) in clients {
            client.source.cancel()
            Darwin.close(fd)
        }
        clients.removeAll()
        if listenFD >= 0 {
            Darwin.close(listenFD)
            listenFD = -1
        }
        if let socketPath {
            unlink(socketPath)
        }
    }

    private func acceptClient(
        handle: @escaping @Sendable (String) async -> String,
        onClientsChanged: @escaping @MainActor (Int) -> Void
    ) {
        let clientFD = Darwin.accept(listenFD, nil, nil)
        guard clientFD >= 0 else { return }

        let source = DispatchSource.makeReadSource(fileDescriptor: clientFD, queue: queue)
        source.setEventHandler { [weak self] in
            self?.read(from: clientFD, handle: handle)
        }
        source.setCancelHandler {
            Darwin.close(clientFD)
        }
        clients[clientFD] = Client(source: source, buffer: Data())
        source.resume()
        notifyClientCount()
    }

    private func read(from fd: Int32, handle: @escaping @Sendable (String) async -> String) {
        var chunk = [UInt8](repeating: 0, count: 4096)
        let count = Darwin.read(fd, &chunk, chunk.count)
        if count <= 0 {
            dropClient(fd)
            return
        }
        clients[fd]?.buffer.append(contentsOf: chunk.prefix(count))
        while let range = clients[fd]?.buffer.firstIndex(of: 10) {
            guard var client = clients[fd] else { return }
            let lineData = client.buffer.prefix(upTo: range)
            client.buffer.removeSubrange(...range)
            clients[fd] = client
            guard let line = String(data: Data(lineData), encoding: .utf8) else { continue }
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            Task { @MainActor in
                let response = await handle(trimmed)
                self.queue.async {
                    self.write(response, to: fd)
                }
            }
        }
    }

    private func write(_ text: String, to fd: Int32) {
        var payload = Array(text.utf8)
        if payload.last != 10 {
            payload.append(10)
        }
        _ = payload.withUnsafeBytes { buffer in
            Darwin.write(fd, buffer.baseAddress, buffer.count)
        }
    }

    private func dropClient(_ fd: Int32) {
        clients[fd]?.source.cancel()
        clients.removeValue(forKey: fd)
        notifyClientCount()
    }

    private func notifyClientCount() {
        let count = clients.count
        let callback = onClientsChanged
        Task { @MainActor in
            callback?(count)
        }
    }
}
