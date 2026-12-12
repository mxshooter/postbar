import Foundation
import Network

final class LoopbackServer: @unchecked Sendable {
    enum ServerError: LocalizedError {
        case failed(String)
        case cancelled
        case timeout
        case invalidRequest

        var errorDescription: String? {
            switch self {
            case .failed(let message):
                return T("Local sign-in listener failed: \(message)", "Локальный обработчик входа не запустился: \(message)")
            case .cancelled:
                return T("Sign-in cancelled.", "Вход отменён.")
            case .timeout:
                return T("Sign-in timed out. Try again.", "Время входа истекло. Попробуйте снова.")
            case .invalidRequest:
                return T("Unexpected sign-in response.", "Неожиданный ответ при входе.")
            }
        }
    }

    private let listener: NWListener
    private let expectedState: String
    private let queue = DispatchQueue(label: "com.mxshooter.postbar.oauth")
    private let lock = NSLock()

    private var continuation: CheckedContinuation<[String: String], Error>?
    private var readyContinuation: CheckedContinuation<Void, Error>?
    private var pendingResult: Result<[String: String], Error>?
    private var finished = false

    init(expectedState: String) throws {
        self.expectedState = expectedState
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        listener = try NWListener(using: parameters)
    }

    func start(timeout: TimeInterval = 300) async throws -> UInt16 {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            lock.lock()
            readyContinuation = continuation
            lock.unlock()

            listener.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    self.resumeReady(.success(()))
                case .failed(let error):
                    self.resumeReady(.failure(ServerError.failed(error.localizedDescription)))
                case .cancelled:
                    self.resumeReady(.failure(ServerError.cancelled))
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                self?.accept(connection)
            }
            listener.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) { [weak self] in
                self?.finish(.failure(ServerError.timeout))
            }
        }

        guard let port = listener.port?.rawValue else {
            throw ServerError.failed("No loopback port")
        }
        return port
    }

    func waitForCallback() async throws -> [String: String] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[String: String], Error>) in
            lock.lock()
            if let result = pendingResult {
                lock.unlock()
                continuation.resume(with: result)
                return
            }
            self.continuation = continuation
            lock.unlock()
        }
    }

    func stop() {
        finish(.failure(ServerError.cancelled))
    }

    private func resumeReady(_ result: Result<Void, Error>) {
        lock.lock()
        let continuation = readyContinuation
        readyContinuation = nil
        lock.unlock()
        continuation?.resume(with: result)
    }

    private func finish(_ result: Result<[String: String], Error>) {
        lock.lock()
        guard !finished else {
            lock.unlock()
            return
        }
        finished = true
        let continuation = self.continuation
        self.continuation = nil
        if continuation == nil { pendingResult = result }
        lock.unlock()

        listener.cancel()
        continuation?.resume(with: result)
    }

    private func accept(_ connection: NWConnection) {
        connection.start(queue: queue)
        receive(on: connection, buffer: Data())
    }

    private func receive(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            var buffer = buffer
            if let data { buffer.append(data) }

            if buffer.count > 32_768 {
                self.respond(connection, success: false)
                self.finish(.failure(ServerError.invalidRequest))
                return
            }
            if let headerEnd = buffer.range(of: Data("\r\n\r\n".utf8)) {
                self.process(buffer[..<headerEnd.lowerBound], connection: connection)
            } else if isComplete || error != nil {
                connection.cancel()
            } else {
                self.receive(on: connection, buffer: buffer)
            }
        }
    }

    private func process(_ data: Data, connection: NWConnection) {
        guard let text = String(data: data, encoding: .utf8),
              let firstLine = text.components(separatedBy: "\r\n").first else {
            reject(connection)
            return
        }
        let parts = firstLine.split(separator: " ")
        guard parts.count >= 2, parts[0] == "GET",
              let components = URLComponents(string: "http://127.0.0.1\(parts[1])") else {
            reject(connection)
            return
        }

        var query: [String: String] = [:]
        for item in components.queryItems ?? [] {
            query[item.name] = item.value ?? ""
        }

        guard query["state"] == expectedState else {
            respond(connection, success: false)
            finish(.failure(OAuthError.stateMismatch))
            return
        }

        if let error = query["error"] {
            respond(connection, success: false)
            finish(.failure(OAuthError.authorization(query["error_description"] ?? error)))
            return
        }

        guard query["code"] != nil else {
            reject(connection)
            return
        }

        respond(connection, success: true)
        finish(.success(query))
    }

    private func reject(_ connection: NWConnection) {
        respond(connection, success: false)
        finish(.failure(ServerError.invalidRequest))
    }

    private func respond(_ connection: NWConnection, success: Bool) {
        let body = success ? successPage() : errorPage()
        let response = """
        HTTP/1.1 200 OK\r
        Content-Type: text/html; charset=utf-8\r
        Content-Length: \(body.utf8.count)\r
        Connection: close\r
        \r
        \(body)
        """
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func successPage() -> String {
        let title = T("Postbar is connected", "Postbar подключён")
        let message = T("You can close this tab and return to Postbar.", "Закройте эту вкладку и вернитесь в Postbar.")
        return page(title: title, message: message, symbol: "✓")
    }

    private func errorPage() -> String {
        let title = T("Sign-in did not finish", "Вход не завершился")
        let message = T("Return to Postbar and try again.", "Вернитесь в Postbar и попробуйте снова.")
        return page(title: title, message: message, symbol: "!")
    }

    private func page(title: String, message: String, symbol: String) -> String {
        """
        <!doctype html>
        <html lang="\(L10n.isRussian ? "ru" : "en")">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>\(title)</title>
        <style>
        :root { color-scheme: light dark; }
        body { margin: 0; min-height: 100vh; display: grid; place-items: center;
               font: 15px/1.5 -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
               background: Canvas; color: CanvasText; }
        main { text-align: center; padding: 40px; }
        .mark { width: 56px; height: 56px; margin: 0 auto 18px; border-radius: 16px;
                display: grid; place-items: center; font-size: 26px; font-weight: 600;
                background: color-mix(in srgb, CanvasText 8%, transparent); }
        h1 { font-size: 22px; font-weight: 600; margin: 0 0 8px; }
        p { margin: 0; opacity: .6; }
        </style>
        </head>
        <body><main><div class="mark">\(symbol)</div><h1>\(title)</h1><p>\(message)</p></main></body>
        </html>
        """
    }
}
