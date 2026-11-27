// swift-tools-version:6.0
// Local build without Xcode: run ./build.sh.
import PackageDescription

let package = Package(
	name: "AirPodsSanity",
	platforms: [.macOS(.v13)],
	products: [.executable(name: "AirPods Sanity", targets: ["AirPodsSanity"])],
	targets: [
		.executableTarget(
			name: "AirPodsSanity",
			path: "AirPods Sanity",
			exclude: ["Assets.xcassets", "AirPods_Sanity.entitlements"]
		),
		.testTarget(name: "AirPodsSanityTests", dependencies: ["AirPodsSanity"]),
	]
)
