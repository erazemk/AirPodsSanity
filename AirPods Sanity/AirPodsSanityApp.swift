//
//  AirPodsSanityApp.swift
//  AirPods Sanity
//
//  Created by Tobias Punke on 25.08.22.
//
//  https://sarunw.com/posts/swiftui-menu-bar-app/
//  https://sarunw.com/posts/how-to-make-macos-menu-bar-app/
//

import AppKit
import ServiceManagement

@main
@MainActor
final class AirPodsSanityApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
	private let routing = InputRouting()
	private let loginItem = SMAppService.mainApp
	private var loginChangeFailed = false
	private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
	private var showInMenuBar = UserDefaults.standard.object(forKey: "ShowInMenuBar") as? Bool ?? true
	private var temporaryReveal: Task<Void, Never>?

	static func main() {
		let app = NSApplication.shared
		let delegate = AirPodsSanityApp()
		app.delegate = delegate
		withExtendedLifetime(delegate) { app.run() }
	}

	func applicationDidFinishLaunching(_ notification: Notification) {
		let image = NSImage(systemSymbolName: "airpodspro", accessibilityDescription: "AirPods Sanity")
		image?.isTemplate = true
		statusItem.button?.image = image
		let menu = NSMenu()
		menu.delegate = self
		menuNeedsUpdate(menu)
		statusItem.menu = menu
		statusItem.isVisible = showInMenuBar
	}

	func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
		if !statusItem.isVisible {
			statusItem.isVisible = true
			temporaryReveal = Task { [weak self] in
				try? await Task.sleep(for: .seconds(10))
				guard !Task.isCancelled else { return }
				self?.statusItem.isVisible = false
			}
		}
		return false
	}

	func menuNeedsUpdate(_ menu: NSMenu) {
		menu.removeAllItems()
		let inputStatus: String
		if !routing.hasEligibleInput {
			inputStatus = String(localized: "No eligible microphone")
		} else if let input = routing.currentInput {
			inputStatus = String(localized: "Input: \(input)")
		} else {
			inputStatus = String(localized: "No default input")
		}
		menu.addItem(withTitle: inputStatus, action: nil, keyEquivalent: "")
		if routing.switchFailed {
			menu.addItem(withTitle: String(localized: "Could not switch input"), action: nil, keyEquivalent: "")
		}
		menu.addItem(.separator())
		if !routing.unrecognizedBluetoothInputs.isEmpty {
			let submenu = NSMenu()
			for input in routing.unrecognizedBluetoothInputs {
				let item = submenu.addItem(withTitle: input.name, action: #selector(toggleAirPods(_:)), keyEquivalent: "")
				item.target = self
				item.representedObject = input.id
				item.state = routing.markedAirPods.contains(input.id) ? .on : .off
			}
			menu.addItem(withTitle: String(localized: "Treat as AirPods"), action: nil, keyEquivalent: "").submenu = submenu
		}
		let loginStatus = loginItem.status
		let login = menu.addItem(withTitle: String(localized: "Launch at login"), action: #selector(toggleLogin(_:)), keyEquivalent: "")
		login.target = self
		login.state = loginStatus == .enabled || loginStatus == .requiresApproval ? .on : .off
		if loginStatus == .requiresApproval {
			menu.addItem(withTitle: String(localized: "Open Login Items Settings"), action: #selector(openLoginSettings), keyEquivalent: "").target = self
		} else if loginChangeFailed {
			menu.addItem(withTitle: String(localized: "Could not change launch at login"), action: nil, keyEquivalent: "")
		}
		let visibility = menu.addItem(withTitle: String(localized: "Show in Menu Bar"), action: #selector(toggleMenuBar), keyEquivalent: "")
		visibility.target = self
		visibility.state = showInMenuBar ? .on : .off
		menu.addItem(.separator())
		menu.addItem(withTitle: String(localized: "Quit AirPods Sanity"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
	}

	@objc private func toggleMenuBar() {
		showInMenuBar.toggle()
		UserDefaults.standard.set(showInMenuBar, forKey: "ShowInMenuBar")
		temporaryReveal?.cancel()
		temporaryReveal = nil
		statusItem.isVisible = showInMenuBar
	}

	@objc private func toggleAirPods(_ item: NSMenuItem) {
		guard let uid = item.representedObject as? String else { return }
		routing.toggleAirPods(uid: uid)
	}

	@objc private func toggleLogin(_ item: NSMenuItem) {
		do {
			if item.state == .on { try loginItem.unregister() } else { try loginItem.register() }
			loginChangeFailed = false
		} catch {
			loginChangeFailed = true
		}
	}

	@objc private func openLoginSettings() {
		SMAppService.openSystemSettingsLoginItems()
	}
}
