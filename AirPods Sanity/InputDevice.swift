struct InputDevice: Equatable, Identifiable {
	enum Kind: Int {
		case builtIn, external, airPods
	}

	let id: String  // Persistent Core Audio UID, not the transient object ID.
	let objectID: UInt32
	let name: String
	let kind: Kind
	var canMarkAsAirPods = false

	static func preferred(from inputs: [Self], current: UInt32?, lidClosed: Bool) -> Self? {
		inputs.filter { !lidClosed || $0.kind != .builtIn }.min {
			// Keep the current input among equally ranked devices to avoid needless switches.
			($0.kind.rawValue, $0.objectID == current ? 0 : 1, $0.id) <
				($1.kind.rawValue, $1.objectID == current ? 0 : 1, $1.id)
		}
	}
}
