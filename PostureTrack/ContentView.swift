
import SwiftUI
import SwiftData

struct ContentView: View {
    @StateObject private var bluetooth: BluetoothManager
    @StateObject private var headphones: HeadphoneMotionManager
    @StateObject private var recorder: RecordingManager
    @StateObject private var transmitter: PhoneDataTransmitter

    init() {
        let bluetoothManager = BluetoothManager()
        let headphoneManager = HeadphoneMotionManager()
        let phoneTransmitter = PhoneDataTransmitter()

        _bluetooth = StateObject(
            wrappedValue: bluetoothManager
        )

        _headphones = StateObject(
            wrappedValue: headphoneManager
        )

        _transmitter = StateObject(
            wrappedValue: phoneTransmitter
        )

        _recorder = StateObject(
            wrappedValue: RecordingManager(
                bluetooth: bluetoothManager,
                headphones: headphoneManager,
                transmitter: phoneTransmitter
            )
        )
    }

    var body: some View {
        TabView {
            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person")
            }

            NavigationStack {
                DeviceView(
                    bluetooth: bluetooth,
                    headphones: headphones
                )
            }
            .tabItem {
                Label("Devices", systemImage: "sensor")
            }

            NavigationStack {
                CollectionView(
                    bluetooth: bluetooth,
                    headphones: headphones,
                    recorder: recorder
                )
            }
            .tabItem {
                Label("Collect", systemImage: "record.circle")
            }

            NavigationStack {
                MonitorView(
                    bluetooth: bluetooth,
                    headphones: headphones
                )
            }
            .tabItem {
                Label("Monitor", systemImage: "waveform")
            }
        }
        .onAppear {
            print("PostureTrack opened — connecting transmitter")
            transmitter.connect()
        }
        .modelContainer(for: Participant.self)
    }
}

#Preview {
    ContentView()
}
