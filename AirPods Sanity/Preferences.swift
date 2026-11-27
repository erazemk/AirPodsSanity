//
// Created by Tobias Punke on 27.08.22.
//

import Foundation

struct Preferences: Decodable {
	let airPodsDeviceNames: [String]?

	enum CodingKeys: String, CodingKey {
		case airPodsDeviceNames = "AirPodsDeviceNames"
	}

	static func migrate(to defaults: UserDefaults) {
		guard defaults.object(forKey: "LegacyAirPodsNames") == nil else { return }
		let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
			.appendingPathComponent("settings.plist")
		let old = url.flatMap { url in
			try? PropertyListDecoder().decode(Self.self, from: Data(contentsOf: url))
		}
		defaults.set(old?.airPodsDeviceNames ?? [], forKey: "LegacyAirPodsNames")
	}
}
