import SwiftUI

struct ContentView: View {
    @State private var manager = TransferManager()

    var body: some View {
        TabView {
            Tab("Send", systemImage: "paperplane") {
                SendView(manager: manager)
            }
            Tab("Receive", systemImage: "tray.and.arrow.down") {
                ReceiveView(manager: manager)
            }
        }
        .task { manager.startListening() }   // every device is ready to receive
    }
}

struct SendView: View {
    let manager: TransferManager
    @State private var host = "127.0.0.1"
    @State private var message = ""

    var body: some View {
        Form {
            Section("Receiver IP") {
                TextField("IP address", text: $host)
            }
            Section("Note") {
                TextField("Type something", text: $message, axis: .vertical)
            }
            Button("Send") {
                manager.send(text: message, to: host)
                message = ""
            }
            .disabled(message.isEmpty || host.isEmpty)

            Section("Status") {
                Text(manager.status)
            }
        }
    }
}

struct ReceiveView: View {
    let manager: TransferManager

    var body: some View {
        List {
            Section("Status") {
                Text(manager.status)
            }
            Section("Received") {
                if manager.received.isEmpty {
                    Text("Nothing yet").foregroundStyle(.secondary)
                }
                ForEach(manager.received) { item in
                    VStack(alignment: .leading) {
                        Text(item.text)
                        Text(item.date, style: .time)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
