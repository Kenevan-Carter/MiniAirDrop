//
//  TransferManager.swift
//  MiniAirDrop
//
//  Created by kenevan carter on 11/28/26.
//

import Foundation
import Network
import Observation

// One received note
struct ReceivedItem: Identifiable {
    let id = UUID()
    let text: String
    let date = Date()
}

// Handles all networking. @Observable = SwiftUI redraws when its properties change.
@MainActor
@Observable
final class TransferManager {
    var received: [ReceivedItem] = []
    var status = "Idle"

    private var listener: NWListener?
    static let port: NWEndpoint.Port = 5555

    // ---------- RECEIVER: wait for incoming TCP connections ----------
    func startListening() {
        guard listener == nil else { return }   // only start once

        do {
            let listener = try NWListener(using: .tcp, on: Self.port)

            listener.stateUpdateHandler = { state in
                Task { @MainActor in self.status = "Listener: \(state)" }
            }

            // runs every time a sender connects
            listener.newConnectionHandler = { connection in
                Task { @MainActor in
                    connection.start(queue: .main)
                    self.readAll(from: connection, soFar: Data())
                }
            }

            listener.start(queue: .main)
            self.listener = listener
        } catch {
            status = "Couldn't start listening: \(error)"
        }
    }

    // TCP delivers data in CHUNKS. Keep reading and appending until the sender says it's done.
    private func readAll(from connection: NWConnection, soFar: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, isComplete, error in
            Task { @MainActor in
                var buffer = soFar
                if let data { buffer.append(data) }

                if isComplete || error != nil {
                    // sender closed the connection, so the message is finished
                    if let text = String(data: buffer, encoding: .utf8), !text.isEmpty {
                        self.received.insert(ReceivedItem(text: text), at: 0)
                    }
                    connection.cancel()
                } else {
                    // more chunks coming
                    self.readAll(from: connection, soFar: buffer)
                }
            }
        }
    }

    // ---------- SENDER: connect, send text, close ----------
    func send(text: String, to host: String) {
        let connection = NWConnection(host: NWEndpoint.Host(host), port: Self.port, using: .tcp)

        connection.stateUpdateHandler = { state in
            Task { @MainActor in
                switch state {
                case .ready:               self.status = "Connected, sending..."
                case .waiting(let error):  self.status = "Can't reach receiver: \(error)"
                case .failed(let error):   self.status = "Failed: \(error)"
                default: break
                }
            }
        }

        connection.start(queue: .main)

        // .finalMessage + isComplete: true = "this is everything, close my side after sending"
        connection.send(content: Data(text.utf8),
                        contentContext: .finalMessage,
                        isComplete: true,
                        completion: .contentProcessed { error in
            Task { @MainActor in
                self.status = (error == nil) ? "Sent!" : "Send failed: \(error!)"
                connection.cancel()
            }
        })
    }
}
