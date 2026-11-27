import Testing
@testable import AirPodsSanity

@Test func selectsMicrophoneAsLidAndConnectionsChange() {
	let builtIn = InputDevice(id: "mac", objectID: 4, name: "MacBook Pro Microphone", kind: .builtIn)
	let desk = InputDevice(id: "usb", objectID: 8, name: "Desk Mic", kind: .external)
	let airPods = InputDevice(id: "bt", objectID: 5, name: "AirPods Pro", kind: .airPods)
	let connected = [airPods, desk, builtIn]

	#expect(InputDevice.preferred(from: connected, current: desk.objectID, lidClosed: false) == builtIn)
	#expect(InputDevice.preferred(from: connected, current: builtIn.objectID, lidClosed: true) == desk)
	#expect(InputDevice.preferred(from: [builtIn, airPods], current: desk.objectID, lidClosed: true) == airPods)
	#expect(InputDevice.preferred(from: connected, current: airPods.objectID, lidClosed: true) == desk)
	#expect(InputDevice.preferred(from: [builtIn], current: builtIn.objectID, lidClosed: true) == nil)
}

@Test func keepsCurrentMicrophoneWhenAnotherHasTheSamePriority() {
	let webcam = InputDevice(id: "camera", objectID: 6, name: "Webcam Mic", kind: .external)
	let desk = InputDevice(id: "desk", objectID: 7, name: "Desk Mic", kind: .external)

	#expect(InputDevice.preferred(from: [webcam, desk], current: desk.objectID, lidClosed: true) == desk)
}
