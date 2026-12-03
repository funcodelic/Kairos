//
//  LocalHTTPServer.swift
//  Kairos
//
//  The smallest HTTP server MCP needs: POST /mcp with a JSON body, one request
//  per connection. It listens on 127.0.0.1 only, so nothing off this Mac can
//  reach it, and every request must carry the token.
//
//  Everything runs on the main queue, which is what lets the handler use the
//  app's main ModelContext directly.
//

import Foundation
import Network

final class LocalHTTPServer {
    enum State {
        case ready
        case failed(String)
    }

    var onStateChange: ((State) -> Void)?

    private let port: Int
    private let token: String
    // Takes a request body, returns the response body; nil means there is nothing
    // to answer (a notification).
    private let handler: (Data) -> Data?

    private var listener: NWListener?
    private var connections: [ObjectIdentifier: NWConnection] = [:]

    private static let maxRequestBytes = 1_000_000
    private static let timeoutSeconds = 30.0

    init(port: Int, token: String, handler: @escaping (Data) -> Data?) {
        self.port = port
        self.token = token
        self.handler = handler
    }

    func start() throws {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        // Loopback only.
        parameters.requiredLocalEndpoint = .hostPort(
            host: "127.0.0.1",
            port: NWEndpoint.Port(rawValue: UInt16(port))!
        )
        let listener = try NWListener(using: parameters)
        listener.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready:
                    self?.onStateChange?(.ready)
                case .failed(let error), .waiting(let error):
                    self?.onStateChange?(.failed(error.localizedDescription))
                default:
                    break
                }
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated {
                self?.accept(connection)
            }
        }
        listener.start(queue: .main)
        self.listener = listener
    }

    func stop() {
        listener?.cancel()
        listener = nil
        connections.values.forEach { $0.cancel() }
        connections = [:]
    }

    // MARK: - Connections

    private func accept(_ connection: NWConnection) {
        connections[ObjectIdentifier(connection)] = connection
        connection.start(queue: .main)
        receive(on: connection, buffer: Data())
        // A client that never finishes its request doesn't get to stay.
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.timeoutSeconds) { [weak self] in
            self?.close(connection)
        }
    }

    private func close(_ connection: NWConnection) {
        guard connections.removeValue(forKey: ObjectIdentifier(connection)) != nil else { return }
        connection.cancel()
    }

    private func receive(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, isComplete, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                var buffer = buffer
                if let data { buffer.append(data) }

                if buffer.count > Self.maxRequestBytes {
                    self.send(status: "413 Content Too Large", on: connection)
                } else if let request = Request(buffer) {
                    self.respond(to: request, on: connection)
                } else if isComplete || error != nil {
                    self.close(connection)
                } else {
                    self.receive(on: connection, buffer: buffer)
                }
            }
        }
    }

    // MARK: - Requests

    private struct Request {
        var method: String
        var path: String
        var headers: [String: String]   // names lowercased
        var body: Data

        // Nil until the whole request has arrived.
        init?(_ data: Data) {
            guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)),
                  let head = String(data: data[data.startIndex..<headerEnd.lowerBound], encoding: .utf8)
            else { return nil }

            var lines = head.components(separatedBy: "\r\n")
            let requestLine = lines.removeFirst().split(separator: " ")
            method = requestLine.first.map(String.init) ?? ""
            path = requestLine.count > 1 ? String(requestLine[1]) : ""

            var headers: [String: String] = [:]
            for line in lines {
                guard let colon = line.firstIndex(of: ":") else { continue }
                let name = line[..<colon].lowercased()
                headers[name] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            }
            self.headers = headers

            let length = max(0, Int(headers["content-length"] ?? "") ?? 0)
            let received = data[headerEnd.upperBound...]
            guard received.count >= length else { return nil }
            body = Data(received.prefix(length))
        }
    }

    private func respond(to request: Request, on connection: NWConnection) {
        // A web page open in a browser must not be able to reach the app: browsers
        // send Origin, and a rebound domain name shows up in Host.
        let allowedHosts = ["127.0.0.1:\(port)", "localhost:\(port)"]
        guard request.headers["origin"] == nil,
              allowedHosts.contains(request.headers["host"] ?? "") else {
            send(status: "403 Forbidden", on: connection)
            return
        }
        guard request.path == "/mcp" else {
            send(status: "404 Not Found", on: connection)
            return
        }
        guard request.headers["authorization"] == "Bearer \(token)" else {
            send(status: "401 Unauthorized", on: connection)
            return
        }
        // No server-initiated stream and no sessions, so POST is the only verb.
        guard request.method == "POST" else {
            send(status: "405 Method Not Allowed", extraHeaders: ["Allow: POST"], on: connection)
            return
        }

        if let body = handler(request.body) {
            send(status: "200 OK", body: body, on: connection)
        } else {
            send(status: "202 Accepted", on: connection)
        }
    }

    private func send(status: String, extraHeaders: [String] = [], body: Data = Data(),
                      on connection: NWConnection) {
        var headers = ["HTTP/1.1 \(status)", "Content-Length: \(body.count)", "Connection: close"]
        if !body.isEmpty { headers.append("Content-Type: application/json") }
        headers += extraHeaders
        var response = Data((headers.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        response.append(body)
        connection.send(content: response, completion: .contentProcessed { [weak self] _ in
            MainActor.assumeIsolated {
                self?.close(connection)
            }
        })
    }
}
