import CoreAudio
import Foundation
import IOKit
import os

@MainActor
final class InputRouting {
	private(set) var unrecognizedBluetoothInputs: [InputDevice] = []
	private(set) var currentInput: String?
	private(set) var hasEligibleInput = false
	private(set) var switchFailed = false
	private(set) var markedAirPods: Set<String>

	private let defaults = UserDefaults.standard
	private let legacyAirPodsNames: Set<String>
	private let log = Logger(subsystem: "eu.punke.AirPods-Sanity", category: "Input")
	private var lidClosed = false
	private var lidMonitor: Task<Void, Never>?

	init() {
		Preferences.migrate(to: defaults)
		markedAirPods = Set(defaults.stringArray(forKey: "AirPodsInputUIDs") ?? [])
		legacyAirPodsNames = Set(defaults.stringArray(forKey: "LegacyAirPodsNames") ?? [])

		// These listeners live with the app. The callbacks don't retain the controller.
		for selector in [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultInputDevice] {
			var property = SystemAudio.address(selector)
			let status = AudioObjectAddPropertyListenerBlock(SystemAudio.system, &property, .main) { [weak self] _, _ in
				Task { @MainActor in self?.refresh() }
			}
			if status != noErr { log.error("Could not observe Core Audio property: \(status)") }
		}

		refresh()
		lidMonitor = Task { [weak self] in
			while !Task.isCancelled {
				try? await Task.sleep(for: .seconds(1), tolerance: .milliseconds(200))
				guard let self, !Task.isCancelled else { return }
				if self.lidClosed != Self.readLidState() { self.refresh() }
			}
		}
	}

	deinit { lidMonitor?.cancel() }

	func toggleAirPods(uid: String) {
		if markedAirPods.remove(uid) == nil { markedAirPods.insert(uid) }
		defaults.set(markedAirPods.sorted(), forKey: "AirPodsInputUIDs")
		refresh()
	}

	private func refresh() {
		lidClosed = Self.readLidState()
		let devices = SystemAudio.inputs(markedAirPods: markedAirPods, legacyAirPodsNames: legacyAirPodsNames)
		unrecognizedBluetoothInputs = devices.filter(\.canMarkAsAirPods)

		var active = SystemAudio.defaultInput
		let preferred = InputDevice.preferred(from: devices, current: active, lidClosed: lidClosed)
		hasEligibleInput = preferred != nil
		switchFailed = false
		if let preferred, preferred.objectID != active {
			let status = SystemAudio.setDefaultInput(preferred.objectID)
			if status == noErr {
				active = preferred.objectID
			} else {
				switchFailed = true
				log.error("Could not set default input: \(status)")
			}
		}
		if let active { SystemAudio.maximizeInputVolume(on: active) }
		currentInput = active.flatMap { id in devices.first { $0.objectID == id }?.name ?? SystemAudio.name(of: id) }
	}

	private static func readLidState() -> Bool {
		// The built-in microphone can remain in Core Audio even when cut off in hardware.
		let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
		guard service != 0 else { return false }
		defer { IOObjectRelease(service) }
		return IORegistryEntryCreateCFProperty(service, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?
			.takeRetainedValue() as? Bool ?? false
	}
}
