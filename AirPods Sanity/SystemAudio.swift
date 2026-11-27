import CoreAudio
import Foundation

enum SystemAudio {
	static let system = AudioObjectID(kAudioObjectSystemObject)

	static func address(
		_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
	) -> AudioObjectPropertyAddress {
		AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
	}

	static var defaultInput: AudioObjectID? {
		let id = number(kAudioHardwarePropertyDefaultInputDevice, on: system)
		return id == kAudioObjectUnknown ? nil : id
	}

	static func setDefaultInput(_ id: AudioObjectID) -> OSStatus {
		var property = address(kAudioHardwarePropertyDefaultInputDevice)
		var id = id
		return AudioObjectSetPropertyData(system, &property, 0, nil, UInt32(MemoryLayout.size(ofValue: id)), &id)
	}

	static func maximizeInputVolume(on id: AudioObjectID) {
		func maximizeVolume(element: AudioObjectPropertyElement) -> Bool {
			var volume = address(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeInput)
			volume.mElement = element
			var settable: DarwinBoolean = false
			guard AudioObjectIsPropertySettable(id, &volume, &settable) == noErr, settable.boolValue else { return false }
			var level: Float32 = 0
			var size = UInt32(MemoryLayout<Float32>.size)
			if AudioObjectGetPropertyData(id, &volume, 0, nil, &size, &level) == noErr, level == 1 { return true }
			level = 1
			return AudioObjectSetPropertyData(id, &volume, 0, nil, UInt32(MemoryLayout<Float32>.size), &level) == noErr
		}
		if maximizeVolume(element: kAudioObjectPropertyElementMain) { return }

		// Some microphones expose gain per input channel instead of a master control.
		var configuration = address(kAudioDevicePropertyStreamConfiguration, scope: kAudioObjectPropertyScopeInput)
		var size: UInt32 = 0
		guard AudioObjectGetPropertyDataSize(id, &configuration, 0, nil, &size) == noErr,
		      size >= MemoryLayout<AudioBufferList>.size else { return }
		let storage = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
		defer { storage.deallocate() }
		guard AudioObjectGetPropertyData(id, &configuration, 0, nil, &size, storage) == noErr else { return }
		let buffers = UnsafeMutableAudioBufferListPointer(storage.assumingMemoryBound(to: AudioBufferList.self))
		let channels = buffers.reduce(UInt32(0)) { $0 + $1.mNumberChannels }
		for channel in 0..<channels {
			_ = maximizeVolume(element: channel + 1)
		}
	}

	static func name(of id: AudioObjectID) -> String? {
		string(kAudioObjectPropertyName, on: id)
	}

	static func inputs(markedAirPods: Set<String>, legacyAirPodsNames: Set<String>) -> [InputDevice] {
		var property = address(kAudioHardwarePropertyDevices)
		var size: UInt32 = 0
		guard AudioObjectGetPropertyDataSize(system, &property, 0, nil, &size) == noErr,
		      size > 0 else { return [] }
		let idSize = MemoryLayout<AudioObjectID>.stride
		var ids = [AudioObjectID](repeating: 0, count: Int(size) / idSize)
		let status = ids.withUnsafeMutableBytes {
			AudioObjectGetPropertyData(system, &property, 0, nil, &size, $0.baseAddress!)
		}
		guard status == noErr else { return [] }

		return ids.prefix(Int(size) / idSize).compactMap { id in
			let inputScope = kAudioObjectPropertyScopeInput
			var streams = address(kAudioDevicePropertyStreams, scope: inputScope)
			var streamSize: UInt32 = 0
			guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &streamSize) == noErr,
			      streamSize > 0,
			      number(kAudioDevicePropertyDeviceIsAlive, on: id) == 1,
			      number(kAudioDevicePropertyDeviceCanBeDefaultDevice, on: id, scope: inputScope) == 1,
			      let uid = string(kAudioDevicePropertyDeviceUID, on: id),
			      let name = Self.name(of: id) else { return nil }

			let transport = number(kAudioDevicePropertyTransportType, on: id)
			let bluetooth = transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
			let knownAirPods = bluetooth && (
				name.localizedCaseInsensitiveContains("AirPods") ||
				string(kAudioObjectPropertyModelName, on: id)?.localizedCaseInsensitiveContains("AirPods") == true ||
				legacyAirPodsNames.contains(name)
			)
			let kind: InputDevice.Kind = if transport == kAudioDeviceTransportTypeBuiltIn {
				.builtIn
			} else if knownAirPods || (bluetooth && markedAirPods.contains(uid)) {
				.airPods
			} else {
				.external
			}
			return InputDevice(id: uid, objectID: id, name: name, kind: kind, canMarkAsAirPods: bluetooth && !knownAirPods)
		}.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
	}

	private static func number(
		_ selector: AudioObjectPropertySelector, on id: AudioObjectID,
		scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
	) -> UInt32? {
		var property = address(selector, scope: scope)
		var value: UInt32 = 0
		var size = UInt32(MemoryLayout.size(ofValue: value))
		return AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr ? value : nil
	}

	private static func string(_ selector: AudioObjectPropertySelector, on id: AudioObjectID) -> String? {
		var property = address(selector)
		var value: Unmanaged<CFString>?
		var size = UInt32(MemoryLayout.size(ofValue: value))
		guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr,
		      let value else { return nil }
		return value.takeRetainedValue() as String
	}
}
