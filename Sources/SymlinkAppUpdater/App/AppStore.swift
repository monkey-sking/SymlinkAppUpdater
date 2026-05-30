import Foundation
import Observation

@MainActor
@Observable
final class AppStore {
    var managedApps: [ManagedApp] = []
    var updateOffersByAppID: [ManagedApp.ID: ManagedUpdateOffer] = [:]
    var selectedAppID: ManagedApp.ID?
    var activeSessionAppID: ManagedApp.ID?
    var activeSession: UpdateSession?
    var isScanning = false
    var statusMessage = ""
    var lastRefreshAt: Date?
    
    var selectedLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(selectedLanguage.rawValue, forKey: "app_language")
            updateInitialStatusMessage()
            refresh()
        }
    }

    private let discoveryService: AppDiscoveryService
    private let layoutGuard: LayoutGuard
    private let sessionCoordinator: UpdateSessionCoordinator
    private let verifier: ManagedUpdateVerifier
    private let driftClassifier: PostUpdateDriftClassifier
    private let repairService: PostUpdateRepairService
    private let planner: ManagedUpdatePlanner
    private let persistence: AppStorePersistence

    init(
        discoveryService: AppDiscoveryService = AppDiscoveryService(),
        layoutGuard: LayoutGuard = LayoutGuard(),
        sessionCoordinator: UpdateSessionCoordinator = UpdateSessionCoordinator(),
        verifier: ManagedUpdateVerifier = ManagedUpdateVerifier(),
        driftClassifier: PostUpdateDriftClassifier = PostUpdateDriftClassifier(),
        repairService: PostUpdateRepairService = PostUpdateRepairService(),
        planner: ManagedUpdatePlanner = ManagedUpdatePlanner(),
        persistence: AppStorePersistence = AppStorePersistence()
    ) {
        self.discoveryService = discoveryService
        self.layoutGuard = layoutGuard
        self.sessionCoordinator = sessionCoordinator
        self.verifier = verifier
        self.driftClassifier = driftClassifier
        self.repairService = repairService
        self.planner = planner
        self.persistence = persistence
        
        let savedLang = UserDefaults.standard.string(forKey: "app_language") ?? "en"
        self.selectedLanguage = AppLanguage(rawValue: savedLang) ?? .english
        
        // Load cached state carefully
        if let snapshot = persistence.load() {
            self.managedApps = snapshot.managedApps
            self.updateOffersByAppID = snapshot.updateOffers
            self.lastRefreshAt = snapshot.lastRefreshAt
            self.selectedAppID = snapshot.managedApps.first?.id
        }
        
        updateInitialStatusMessage()
    }

    private func updateInitialStatusMessage() {
        if lastRefreshAt == nil {
            statusMessage = "Scan your Applications folder to find external-drive apps."
        } else {
            statusMessage = "Loaded cached app state."
        }
    }

    var selectedApp: ManagedApp? {
        managedApps.first { $0.id == selectedAppID }
    }

    var managedAppCount: Int {
        managedApps.count
    }

    var supportedAppCount: Int {
        managedApps.filter { $0.updaterFamily == .sparkle || $0.updaterFamily == .squirrel }.count
    }

    var attentionCount: Int {
        managedApps.filter(\.needsAttention).count
    }

    func refresh() {
        guard !isScanning else { return }
        isScanning = true
        
        Task {
            do {
                let apps = try await discoveryService.scanApplications()
                
                let existingIDs = Set(apps.map(\.id))
                self.updateOffersByAppID = self.updateOffersByAppID.filter { existingIDs.contains($0.key) }
                
                self.managedApps = apps
                self.lastRefreshAt = .now
                self.statusMessage = apps.isEmpty
                    ? "No managed external-drive apps were found in /Applications."
                    : "Found \(apps.count) managed app(s)."

                if let selectedAppID, apps.contains(where: { $0.id == selectedAppID }) == false {
                    self.selectedAppID = apps.first?.id
                } else if self.selectedAppID == nil {
                    self.selectedAppID = apps.first?.id
                }
                
                await checkAllUpdates(apps: apps)
                persistence.save(managedApps: managedApps, updateOffers: updateOffersByAppID, lastRefreshAt: lastRefreshAt)
                
            } catch {
                self.statusMessage = "Couldn't scan /Applications right now."
            }
            self.isScanning = false
        }
    }

    private func checkAllUpdates(apps: [ManagedApp]) async {
        for app in apps {
            if app.updaterFamily != .unsupported {
                let session = await sessionCoordinator.prepareSession(for: app)
                if let offer = session.updateOffer {
                    self.updateOffersByAppID[app.id] = offer
                }
            }
        }
    }

    func select(app: ManagedApp) {
        selectedAppID = app.id
    }

    func preflight(for app: ManagedApp) -> PreflightResult {
        layoutGuard.preflight(app: app)
    }

    func reviewManagedUpdatePath(for app: ManagedApp) {
        activeSessionAppID = app.id
        selectedAppID = app.id
        
        Task {
            let session = await sessionCoordinator.prepareSession(for: app)
            self.activeSession = session
            if let updateOffer = session.updateOffer {
                updateOffersByAppID[app.id] = updateOffer
            }
        }
    }

    func prepareSafeWorkspace(for app: ManagedApp) {
        activeSessionAppID = app.id
        selectedAppID = app.id
        
        if var session = activeSession {
            session.phase = .preparing
            activeSession = session
        }

        Task {
            do {
                let session = try await sessionCoordinator.prepareWorkspace(for: app)
                self.activeSession = session
                if let updateOffer = session.updateOffer {
                    self.updateOffersByAppID[app.id] = updateOffer
                }
                self.statusMessage = "Prepared a managed workspace for \(app.displayName)."
            } catch {
                self.activeSession = UpdateSession.preview(
                    phase: .blocked,
                    outcome: .blocked(reason: "Couldn't prepare a safe workspace for this app right now."),
                    headline: "Couldn't prepare the workspace",
                    detailMessage: "The current layout is reviewable, but the local workspace couldn't be created."
                )
                self.statusMessage = "Couldn't prepare a managed workspace for \(app.displayName)."
            }
        }
    }

    func executeManagedUpdate(for app: ManagedApp) {
        activeSessionAppID = app.id
        selectedAppID = app.id
        
        if var session = activeSession {
            session.phase = .applying
            session.statusDetail = "Starting installation..."
            activeSession = session
        }

        Task {
            do {
                let session = try await sessionCoordinator.executeManagedUpdate(for: app) { [weak self] progress in
                    guard let self else { return }
                    self.activeSession?.statusDetail = progress
                    self.statusMessage = progress
                }
                
                self.activeSession = session
                if let updateOffer = session.updateOffer {
                    self.updateOffersByAppID[app.id] = updateOffer
                }

                switch session.outcome {
                case .completed(let installedVersion):
                    self.statusMessage = installedVersion != nil 
                        ? "Installed v\(installedVersion!)" 
                        : "Update completed"
                case .failed(let reason):
                    self.statusMessage = reason
                case .blocked(let reason):
                    self.statusMessage = reason
                default:
                    self.statusMessage = "Update finished."
                }
                persistence.save(managedApps: managedApps, updateOffers: updateOffersByAppID, lastRefreshAt: lastRefreshAt)
            } catch {
                self.statusMessage = "Update failed: \(error.localizedDescription)"
                self.activeSession?.phase = .blocked
                self.activeSession?.outcome = .failed(reason: error.localizedDescription)
            }
        }
    }

    func startManagedUpdate(for app: ManagedApp) {
        activeSessionAppID = app.id
        selectedAppID = app.id
        
        // Show immediate loading indicator in UI
        self.activeSession = UpdateSession.preview(
            phase: .preparing,
            outcome: .idle,
            headline: "Checking for updates",
            detailMessage: "Checking update details..."
        )
        self.statusMessage = "Checking for updates..."
        
        Task {
            let initialSession = await sessionCoordinator.prepareSession(for: app)
            self.activeSession = initialSession
            
            if let updateOffer = initialSession.updateOffer {
                updateOffersByAppID[app.id] = updateOffer
            }
            
            guard initialSession.phase == .readyForReview else {
                self.statusMessage = "Update blocked or not available."
                return
            }
            
            self.activeSession?.phase = .preparing
            self.statusMessage = "Preparing workspace for \(app.displayName)..."
            
            do {
                let preparedSession = try await sessionCoordinator.prepareWorkspace(for: app)
                self.activeSession = preparedSession
                
                self.activeSession?.phase = .applying
                self.statusMessage = "Downloading & Installing..."
                self.activeSession?.statusDetail = "Starting installation..."
                
                let finalSession = try await sessionCoordinator.executeManagedUpdate(for: app) { [weak self] progress in
                    guard let self else { return }
                    self.activeSession?.statusDetail = progress
                    self.statusMessage = progress
                }
                
                self.activeSession = finalSession
                
                switch finalSession.outcome {
                case .completed(let installedVersion):
                    self.statusMessage = installedVersion != nil 
                        ? "Successfully updated to v\(installedVersion!)" 
                        : "Update successful"
                    self.refresh()
                case .failed(let reason), .blocked(let reason):
                    self.statusMessage = reason
                default:
                    self.statusMessage = "Update finished."
                    self.refresh()
                }
                persistence.save(managedApps: managedApps, updateOffers: updateOffersByAppID, lastRefreshAt: lastRefreshAt)
            } catch {
                self.statusMessage = "Update failed: \(error.localizedDescription)"
                self.activeSession?.phase = .blocked
                self.activeSession?.outcome = .failed(reason: error.localizedDescription)
            }
        }
    }

    func unlock(app: ManagedApp) {
        statusMessage = "Attempting to unlock \(app.displayName)..."
        
        Task {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/chflags")
            process.arguments = ["-R", "nouchg", app.realBundleURL.path]
            
            do {
                try process.run()
                process.waitUntilExit()
                
                if process.terminationStatus == 0 {
                    self.statusMessage = "Successfully unlocked \(app.displayName)."
                    self.refresh()
                } else {
                    self.statusMessage = "Failed to unlock \(app.displayName). Check permissions."
                }
            } catch {
                self.statusMessage = "Error running unlock command: \(error.localizedDescription)"
            }
        }
    }

    func clearSession() {
        activeSessionAppID = nil
        activeSession = nil
    }

    func repair(app: ManagedApp) {
        statusMessage = "Repairing \(app.displayName)..."
        
        Task {
            let session = await sessionCoordinator.prepareSession(for: app)
            let report = session.verificationReport ?? verifier.verify(app: app)
            let action = driftClassifier.classify(app: app, verificationReport: report)
            
            do {
                let plan = planner.makePlan(for: app)
                _ = try await sessionCoordinator.prepareWorkspace(for: app)
                
                _ = try repairService.repair(
                    app: app,
                    action: action,
                    workspace: plan.workspace
                )
                
                self.statusMessage = "Repair successful. App migrated back to external drive."
                self.refresh()
            } catch {
                self.statusMessage = "Repair failed: \(error.localizedDescription)"
            }
        }
    }

    func session(for app: ManagedApp) -> UpdateSession? {
        guard activeSessionAppID == app.id else {
            return nil
        }

        return activeSession
    }

    func updateOffer(for app: ManagedApp) -> ManagedUpdateOffer? {
        if activeSessionAppID == app.id, let updateOffer = activeSession?.updateOffer {
            return updateOffer
        }

        return updateOffersByAppID[app.id]
    }
}
