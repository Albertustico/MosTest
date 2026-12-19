import SwiftUI
import CoreLocation
import CoreMotion
import UIKit

final class Sensors: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var speed: Double? = nil
    @Published var gForce: Double? = nil
    @Published private(set) var topSpeed = UserDefaults.standard.double(forKey: "topSpeed")
    @Published var gpsStatus = "GPS WARTET"
    private let location = CLLocationManager()
    private let motion = CMMotionManager()
    private var running = false

    override init() {
        super.init()
        location.delegate = self
        location.desiredAccuracy = kCLLocationAccuracyBest
        location.activityType = .fitness
        location.distanceFilter = kCLDistanceFilterNone
    }

    func start() {
        guard !running else { return }
        running = true
        updateAuthorization()
        if motion.isAccelerometerAvailable {
            motion.accelerometerUpdateInterval = 0.1
            motion.startAccelerometerUpdates(to: .main) { [weak self] data, error in
                guard let self = self, self.running else { return }
                guard let a = data?.acceleration, error == nil else {
                    self.gForce = nil; return
                }
                self.gForce = sqrt(a.x*a.x + a.y*a.y + a.z*a.z)
            }
        }
    }

    func stop() {
        running = false
        location.stopUpdatingLocation()
        motion.stopAccelerometerUpdates()
        speed = nil
        gForce = nil
        gpsStatus = "GPS PAUSIERT"
    }

    private func updateAuthorization() {
        guard running else { return }
        switch location.authorizationStatus {
        case .notDetermined: location.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            gpsStatus = "GPS SUCHT SIGNAL"
            location.startUpdatingLocation()
        case .denied, .restricted:
            speed = nil
            gpsStatus = "GPS NICHT ERLAUBT"
        @unknown default: gpsStatus = "GPS NICHT VERFÜGBAR"
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        updateAuthorization()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard running, let fix = locations.last else { return }
        guard abs(fix.timestamp.timeIntervalSinceNow) < 5,
              fix.horizontalAccuracy >= 0, fix.horizontalAccuracy <= 50,
              fix.speed >= 0, fix.speedAccuracy >= 0, fix.speedAccuracy <= 5 else {
            speed = nil; gpsStatus = "GPS SUCHT SIGNAL"; return
        }
        let value = fix.speed * 3.6
        speed = value
        gpsStatus = "GPS LIVE"
        if value > topSpeed {
            topSpeed = value
            UserDefaults.standard.set(value, forKey: "topSpeed")
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard running else { return }
        speed = nil
        gpsStatus = "GPS NICHT VERFÜGBAR"
    }

    func reset() {
        topSpeed = 0
        UserDefaults.standard.set(0.0, forKey: "topSpeed")
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
}

@main
struct MosTestApp: App {
    var body: some Scene {
        WindowGroup { HUDView().preferredColorScheme(.dark) }
    }
}

struct HUDView: View {
    @StateObject private var sensors = Sensors()
    @Environment(\.scenePhase) private var scenePhase
    private let mint = Color(red: 47/255, green: 1, blue: 207/255)
    private let background = Color(red: 11/255, green: 14/255, blue: 19/255)

    private func number(_ value: Double?, digits: Int = 1) -> String {
        guard let value = value else { return "—" }
        return String(format: "%.*f", digits, value)
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("MO'S / HUD").font(.system(size: 13, weight: .heavy, design: .monospaced)).tracking(3)
                        Spacer()
                        Circle().fill(sensors.speed == nil ? Color.gray : mint).frame(width: 7, height: 7)
                        Text(sensors.gpsStatus).font(.system(size: 9, weight: .semibold, design: .monospaced))
                    }
                    .foregroundStyle(mint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("VELOCITY").font(.system(size: 12, weight: .semibold)).tracking(4).foregroundStyle(.secondary)
                        Text(number(sensors.speed))
                            .font(.system(size: 100, weight: .ultraLight, design: .monospaced))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.35)
                            .foregroundStyle(mint)
                            .accessibilityLabel("Geschwindigkeit \(number(sensors.speed)) Kilometer pro Stunde")
                        Text("KM/H").font(.system(size: 14, weight: .bold, design: .monospaced)).tracking(4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 28)
                    Rectangle().fill(mint.opacity(0.25)).frame(height: 1)
                    HStack(spacing: 12) {
                        metric("TOP SPEED", number(sensors.topSpeed), "KM/H")
                        metric("G-FORCE", number(sensors.gForce, digits: 2), "G")
                    }
                    Text("ACCELEROMETER / INKL. GRAVITATION")
                        .font(.system(size: 9, design: .monospaced)).tracking(1).foregroundStyle(.secondary)
                    Spacer(minLength: 24)
                    HStack(spacing: 12) {
                        Button(action: sensors.reset) {
                            Label("Reset", systemImage: "arrow.counterclockwise")
                                .font(.system(size: 17, weight: .bold)).frame(maxWidth: .infinity).frame(height: 58)
                                .foregroundStyle(background).background(mint, in: RoundedRectangle(cornerRadius: 16))
                        }
                        Button {
                            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
                        } label: {
                            Image(systemName: "waveform").font(.system(size: 22, weight: .medium))
                                .foregroundStyle(mint).frame(width: 58, height: 58)
                                .background(mint.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
                        }.accessibilityLabel("Haptic Feedback testen")
                    }.buttonStyle(.plain)
                    Text("NATIVE SENSOR TEST     /     01").font(.system(size: 10, design: .monospaced)).tracking(2).foregroundStyle(.secondary)
                }
                .padding(22)
                .frame(minHeight: geo.size.height)
            }
        }
        .background(background.ignoresSafeArea())
        .onAppear { if scenePhase == .active { sensors.start() } }
        .onChange(of: scenePhase) { phase in
            if phase == .active { sensors.start() } else { sensors.stop() }
        }
        .onDisappear { sensors.stop() }
    }

    private func metric(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(1).foregroundStyle(.secondary)
            Text(value).font(.system(size: 37, weight: .light, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.4).monospacedDigit()
            Text(unit).font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundStyle(mint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.white.opacity(0.08)))
    }
}
