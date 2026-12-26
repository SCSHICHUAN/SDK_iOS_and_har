//
//  AppDelegate.swift
//  MacPro
//
//  Created by shichuan on 2026/12/21.
//

import Cocoa

@main
class AppDelegate: NSObject, NSApplicationDelegate {
    private var mcpServer: MCPHTTPServer?

    func startMCPServer() {
        do {
            try mcpServer?.start()
            NSLog("MacPro MCP server started")
        } catch {
            NSLog("MacPro MCP failed to start: %@", error.localizedDescription)
        }
    }

    func stopMCPServer() {
        mcpServer?.stop()
        NSLog("MacPro MCP server stopped")
    }

    var isMCPServerRunning: Bool { mcpServer?.isRunning ?? false }


    func applicationDidFinishLaunching(_ aNotification: Notification) {
        let provider = MCPSceneProvider(
            snapshot: {
                DispatchQueue.main.sync {
                    (NSApp.windows.compactMap { $0.contentViewController as? ViewController }.first)?.mcpSceneSnapshot() ?? []
                }
            },
            renameMesh: { meshID, name in
                DispatchQueue.main.sync {
                    guard let viewController = NSApp.windows.compactMap({ $0.contentViewController as? ViewController }).first else {
                        return .failure(NSError(domain: "MacProMCP", code: 3, userInfo: [NSLocalizedDescriptionKey: "MacPro window is not ready"]))
                    }
                    return viewController.mcpRenameMesh(meshID: meshID, name: name)
                }
            },
            selectMesh: { meshID in
                DispatchQueue.main.sync {
                    guard let viewController = NSApp.windows.compactMap({ $0.contentViewController as? ViewController }).first else {
                        return .failure(NSError(domain: "MacProMCP", code: 3, userInfo: [NSLocalizedDescriptionKey: "MacPro window is not ready"]))
                    }
                    return viewController.mcpSelectMesh(meshID: meshID)
                }
            },
            models: {
                DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpModels() }.first ?? [] }
            },
            currentModel: {
                DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpCurrentModel() }.first ?? [:] }
            },
            geometry: { meshID, detail, maxVertices in
                DispatchQueue.main.sync {
                    guard let viewController = NSApp.windows.compactMap({ $0.contentViewController as? ViewController }).first else { return .failure(NSError(domain: "MacProMCP", code: 3, userInfo: [NSLocalizedDescriptionKey: "MacPro window is not ready"])) }
                    return viewController.mcpMeshGeometry(meshID: meshID, detail: detail, maxVertices: maxVertices)
                }
            },
            preview: { meshID in
                DispatchQueue.main.sync {
                    guard let viewController = NSApp.windows.compactMap({ $0.contentViewController as? ViewController }).first else { return .failure(NSError(domain: "MacProMCP", code: 3, userInfo: [NSLocalizedDescriptionKey: "MacPro window is not ready"])) }
                    return viewController.mcpPreview(meshID: meshID)
                }
            },
            rotate: { dx, dy in DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpRotate(dx: dx, dy: dy) }.first ?? .failure(NSError(domain: "MacProMCP", code: 3)) } },
            zoom: { amount in DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpZoom(amount: amount) }.first ?? .failure(NSError(domain: "MacProMCP", code: 3)) } },
            pan: { x, y in DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpPan(x: x, y: y) }.first ?? .failure(NSError(domain: "MacProMCP", code: 3)) } },
            resetView: { DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpResetView() }.first ?? .failure(NSError(domain: "MacProMCP", code: 3)) } },
            isolate: { meshID in DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpIsolate(meshID: meshID) }.first ?? .failure(NSError(domain: "MacProMCP", code: 3)) } },
            showAll: { DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpShowAll() }.first ?? .failure(NSError(domain: "MacProMCP", code: 3)) } },
            fillAnnotation: { meshID, partID, name in DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpFillAnnotation(meshID: meshID, partID: partID, name: name) }.first ?? .failure(NSError(domain: "MacProMCP", code: 3)) } },
            saveAnnotation: { meshID in DispatchQueue.main.sync { NSApp.windows.compactMap { ($0.contentViewController as? ViewController)?.mcpSaveAnnotation(meshID: meshID) }.first ?? .failure(NSError(domain: "MacProMCP", code: 3)) } }
        )
        mcpServer = MCPHTTPServer(provider: provider)
        startMCPServer()
    }

    func applicationWillTerminate(_ aNotification: Notification) {
        mcpServer?.stop()
        mcpServer = nil
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            sender.activate(ignoringOtherApps: true)
            let windows = sender.windows.filter { $0.styleMask.contains(.titled) }
            for window in windows {
                window.makeKeyAndOrderFront(nil)
                window.orderFrontRegardless()
            }
        }
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }


}

