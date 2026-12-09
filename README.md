# PostureTrack – iOS Application

## Overview

PostureTrack is an iOS application developed using **Swift and SwiftUI** to collect, synchronize, and transmit real-time motion data from two wearable sensing systems: a Seeed XIAO nRF52840 microcontroller equipped with dual MPU-6050 IMU sensors and Apple AirPods Pro 3.

The application serves as the central communication hub between the wearable devices and the machine learning backend, integrating head and back movement data to support real-time posture detection.

## System Architecture

The application integrates three primary components:

- **XIAO nRF52840 + Dual MPU-6050:** Collects accelerometer and gyroscope measurements from the upper and lower back.
- **AirPods Pro 3:** Provides head-motion measurements through Apple's CoreMotion framework.
- **iPhone Application:** Collects data from both sensing systems, synchronizes measurements, and transmits them to the Python backend.

## Key Features

- **Bluetooth Connectivity:** Connects to the XIAO microcontroller through Bluetooth Low Energy (BLE) to receive upper- and lower-back sensor measurements.
- **Head Motion Tracking:** Uses Apple's `CMHeadphoneMotionManager` to access AirPods motion data, including pitch, roll, yaw, rotation rate, gravity, and user acceleration.
- **Multimodal Data Synchronization:** Coordinates both sensor streams using timestamps and clock-offset adjustments to align head and back movement measurements.
- **Recording Management:** Supports standard 60-second recording sessions and continuous recording with manual stopping.
- **Real-Time Data Transmission:** Sends collected sensor measurements from the iPhone to the local Python backend through a WebSocket connection.

## Application Architecture

The application is organized into several components:

| Component | Responsibility |
|---|---|
| `BluetoothManager.swift` | Manages BLE connectivity and receives XIAO sensor data. |
| `HeadphoneMotionManager.swift` | Collects AirPods motion measurements using CoreMotion. |
| `RecordingManager.swift` | Coordinates sensor collection, synchronization, and recording sessions. |
| `PhoneDataTransmitter.swift` | Packages and transmits sensor data to the Python backend. |
| `SensorModels.swift` | Defines sensor data structures. |
| `CSVExporter.swift` | Supports exporting collected sensor recordings. |

## Data Flow

1. The XIAO collects upper- and lower-back motion measurements and transmits them to the iPhone through BLE.
2. AirPods Pro 3 provide head-motion measurements to the iPhone through Apple's CoreMotion framework.
3. The application timestamps and aligns measurements from both sensing systems.
4. `PhoneDataTransmitter` sends the collected data to the Mac through a local network WebSocket connection.
5. The Python backend receives and processes the data for real-time machine learning inference.
6. Posture predictions are displayed through a locally hosted Streamlit dashboard.

## Technologies Used

- Swift
- SwiftUI
- CoreBluetooth
- CoreMotion
- SwiftData
- WebSocket communication
- Xcode

## Setup and Requirements

### Requirements

- macOS with Xcode installed
- Compatible iPhone running the application
- Seeed XIAO nRF52840 microcontroller
- Two MPU-6050 IMU sensors
- Apple AirPods Pro 3
- Local network connection between the iPhone and Mac

### Running the Application

1. Clone the repository:

   ```bash
   git clone https://github.com/YOUR_USERNAME/PostureTrack-iOS.git
   ```

2. Open `PostureTrack.xcodeproj` in Xcode.
3. Select the PostureTrack application target.
4. Configure your development team and signing settings.
5. Connect a compatible iPhone and select it as the run destination.
6. Verify that the XIAO microcontroller is powered on and advertising over BLE.
7. Ensure the iPhone and Mac are connected to the same local network.
8. Configure the backend IP address and port in the application if necessary.
9. Build and run the application.

## Future Work

Future improvements include enabling continuous background monitoring, allowing users to independently put on and activate the posture detection brace, and expanding data collection across more participants and posture categories. Additional sensor-derived features and posture classifications could also improve the model's generalizability and monitoring capabilities.

## Project Context

PostureTrack is part of a multimodal wearable posture detection project that combines upper-back, lower-back, and head-motion measurements to support automated posture classification.

The iOS application provides the connection between wearable sensing hardware and the machine learning system.
