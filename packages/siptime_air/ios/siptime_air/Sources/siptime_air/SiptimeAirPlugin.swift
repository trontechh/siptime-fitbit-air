import Flutter
import UIKit
import UserNotifications

/// iOS can deliver a local notification when the Flutter engine is suspended.
/// A user-owned Shortcuts automation forwards "Water break" alerts to AirBuzz.
/// The app never interprets notification acceptance as a successful wrist tap.
public final class SiptimeAirPlugin: NSObject, FlutterPlugin, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private let key = "siptime.plan"
    private let prefix = "siptime.water."
    private var busy = false
    private var channel: FlutterMethodChannel?
    private static let shared = SiptimeAirPlugin()
    private let category = "siptime.question"

    // A background action can launch the app before any Flutter view exists.
    public static func prepareNotifications() {
        let plugin = shared
        plugin.center.delegate = plugin
        plugin.configureActions()
    }

    // Action titles are set on an iOS category, so each distinct serving
    // needs its own category, including a partial glass at the end of a plan.
    private func configureActions(adding: [Int] = []) {
        let raw = UserDefaults.standard.string(forKey: key) ?? "{}"
        let saved = (try? JSONSerialization.jsonObject(with: Data(raw.utf8))) as? [String: Any]
        let volumes = Set((saved?["amounts"] as? [Int] ?? []) + adding)
        func buttons(_ identifier: String, _ label: String) -> UNNotificationCategory {
            let log = UNNotificationAction(identifier: "siptime.yes", title: label, options: [])
            let skip = UNNotificationAction(identifier: "siptime.no", title: "Skip", options: [])
            return UNNotificationCategory(identifier: identifier, actions: [log, skip], intentIdentifiers: [], options: [])
        }
        var categories: Set<UNNotificationCategory> = [buttons(category, "Log this drink")]
        for volume in volumes {
            categories.insert(buttons(category + ".\(volume)", "＋ Drank \(volume) mL"))
        }
        center.setNotificationCategories(categories)
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "app.siptime/air", binaryMessenger: registrar.messenger())
        let plugin = shared
        plugin.channel = channel
        prepareNotifications()
        registrar.addMethodCallDelegate(plugin, channel: channel)
    }

    public func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse, withCompletionHandler completion: @escaping () -> Void) {
        DispatchQueue.main.async {
            defer { completion() }
            let note = response.notification
            let request = note.request
            let prefs = UserDefaults.standard
            let now = Date()
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .current
            guard request.content.categoryIdentifier == self.category ||
                  request.content.categoryIdentifier.hasPrefix(self.category + "."),
                  response.actionIdentifier == "siptime.yes" || response.actionIdentifier == "siptime.no",
                  calendar.isDate(note.date, inSameDayAs: now),
                  let ml = request.content.userInfo["ml"] as? Int, (1...2000).contains(ml),
                  note.date.timeIntervalSince1970 > prefs.double(forKey: "siptime.cleared") else { return }

            let day = String(calendar.component(.year, from: now) * 10000 +
                calendar.component(.month, from: now) * 100 + calendar.component(.day, from: now))
            let id = request.identifier + "." + String(Int64(note.date.timeIntervalSince1970 * 1000))
            var answered = prefs.stringArray(forKey: "siptime.answered") ?? []
            guard !answered.contains(id) else { return }
            if response.actionIdentifier == "siptime.yes" {
                let raw = prefs.string(forKey: "siptime.log") ?? "{}"
                guard var log = try? JSONDecoder().decode([String: [[String: Int]]].self, from: Data(raw.utf8)) else { return }
                let plan = prefs.string(forKey: self.key) ?? "{}"
                let settings = (try? JSONSerialization.jsonObject(with: Data(plan.utf8))) as? [String: Any]
                let goal = settings?["goal"] as? Int ?? 2000
                var drink = ["at": Int(now.timeIntervalSince1970 * 1000), "ml": ml, "goal": goal]
                if ml == (settings?["glass"] as? Int ?? 250) { drink["glasses"] = 1 }
                log[day, default: []].append(drink)
                guard let updated = try? JSONEncoder().encode(log) else { return }
                prefs.set(String(decoding: updated, as: UTF8.self), forKey: "siptime.log")
                self.channel?.invokeMethod("logChanged", arguments: nil)
            }
            answered.append(id)
            prefs.set(Array(answered.suffix(128)), forKey: "siptime.answered")
            center.removeDeliveredNotifications(withIdentifiers: [request.identifier])
        }
    }

    private func clearPrompts() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "siptime.cleared")
        center.removeAllDeliveredNotifications()
    }

    public func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void) {
        if #available(iOS 14.0, *) { completion([.banner, .list]) }
        else { completion([.alert]) }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "settings", "store", "shortcuts":
            let links = ["store": "https://apps.apple.com/app/id6837801723", "shortcuts": "shortcuts://",
                         "settings": UIApplication.openSettingsURLString]
            guard let text = links[call.method], let url = URL(string: text) else { return result(false) }
            UIApplication.shared.open(url) { ok in result(ok) }
        case "log":
            guard args["previous"] as? String == UserDefaults.standard.string(forKey: "siptime.log") else {
                return result(failure("STALE", "Drink history has changed. Check the latest total."))
            }
            guard let log = args["log"] as? String else {
                return result(failure("LOG", "Invalid drink log."))
            }
            UserDefaults.standard.set(log, forKey: "siptime.log")
            clearPrompts()
            result(nil)
        case "status":
            center.getNotificationSettings { settings in
                self.center.getPendingNotificationRequests { requests in
                    DispatchQueue.main.async {
                        let allowed = [.authorized, .provisional].contains(settings.authorizationStatus)
                        var state: [String: Any] = [
                            "notifications": allowed,
                            "iosMajor": ProcessInfo.processInfo.operatingSystemVersion.majorVersion,
                            "pending": requests.filter { $0.identifier.hasPrefix(self.prefix) }.count
                        ]
                        if let plan = UserDefaults.standard.string(forKey: self.key) { state["plan"] = plan }
                        state["log"] = UserDefaults.standard.string(forKey: "siptime.log")
                        result(state)
                    }
                }
            }
        case "test", "save":
            guard !busy else { return result(failure("BUSY", "Wait for the last change to finish.")) }
            busy = true
            let finish: FlutterResult = { value in
                DispatchQueue.main.async {
                    self.busy = false
                    result(value)
                }
            }
            let test = call.method == "test"
            let wrist = args["wrist"] as? Bool ?? false
            let enabled = args["enabled"] as? Bool ?? false
            if !test && !enabled, let json = args["plan"] as? String {
                replace([], json: json, finish: finish)
                return
            }
            center.requestAuthorization(options: [.alert]) { granted, _ in
                guard granted else {
                    return finish(self.failure("NOTIFICATIONS", "Allow Siptime notifications in Settings."))
                }
                if test {
                    self.configureActions(adding: [args["glass"] as? Int ?? 250])
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 8, repeats: false)
                    let request = UNNotificationRequest(identifier: "siptime.test",
                        content: self.content(wrist: wrist, ml: args["glass"] as? Int ?? 250), trigger: trigger)
                    self.center.add(request) { error in
                        if let error { finish(self.failure("TEST", error.localizedDescription)) }
                        else { finish("queued") }
                    }
                    return
                }
                guard let json = args["plan"] as? String,
                      let times = args["minutes"] as? [Int], let days = args["days"] as? [Int],
                      !days.isEmpty, !times.isEmpty,
                      times.allSatisfy({ (0..<1440).contains($0) }),
                      days.allSatisfy({ (1...7).contains($0) }) else {
                    return finish(self.failure("INVALID", "Select at least one day and time."))
                }
                // One recurring request per time for a daily plan. Otherwise use
                // a weekly request for each selected day and time. Local wall time.
                let weekdays: [Int?] = days.count == 7 ? [nil] : days.map { ($0 % 7) + 1 }
                var requests: [UNNotificationRequest] = []
                let amounts = args["amounts"] as? [Int] ?? []
                self.configureActions(adding: amounts + [250])
                for weekday in weekdays {
                    for (index,minute) in times.enumerated() {
                        var date = DateComponents()
                        date.weekday = weekday
                        date.hour = minute / 60
                        date.minute = minute % 60
                        let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
                        let id = self.prefix + String(weekday ?? 0) + "." + String(minute)
                        let volume = index < amounts.count ? amounts[index] : 250
                        let goal = args["goal"] as? Int ?? 2000
                        let detail = "Reminder \(index + 1) of \(times.count)  ·  \(goal) mL daily goal"
                        requests.append(UNNotificationRequest(identifier: id,
                            content: self.content(wrist: wrist, ml: volume, detail: detail), trigger: trigger))
                    }
                }
                guard requests.count <= 60 else {
                    return finish(self.failure("LIMIT", "Choose fewer times or use every day."))
                }
                self.replace(requests, json: json, finish: finish)
            }
        default: result(FlutterMethodNotImplemented)
        }
    }

    private func content(wrist: Bool, ml: Int, detail: String = "Siptime test") -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = wrist ? "Water break" : "Drink water"
        content.subtitle = "Time for a sip  ·  \(ml) mL"
        content.body = detail
        content.categoryIdentifier = category + ".\(ml)"
        content.userInfo = ["ml": ml]
        content.threadIdentifier = "siptime.hydration"
        return content
    }

    private func failure(_ code: String, _ message: String) -> FlutterError {
        FlutterError(code: code, message: message, details: nil)
    }

    private func replace(_ requests: [UNNotificationRequest], json: String, finish: @escaping FlutterResult) {
        center.getPendingNotificationRequests { current in
            let old = current.filter { $0.identifier.hasPrefix(self.prefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: old.map(\.identifier) + ["siptime.test"])
            self.install(requests) { success in
                if success {
                    UserDefaults.standard.set(json, forKey: self.key)
                    self.clearPrompts()
                    finish(nil)
                } else {
                    self.center.removePendingNotificationRequests(withIdentifiers: requests.map(\.identifier))
                    self.install(old) { restored in
                        let message = restored ? "Couldn't save. Your previous schedule is still active." :
                            "Couldn't restore the schedule. Please save again."
                        finish(self.failure("SCHEDULE", message))
                    }
                }
            }
        }
    }

    private func install(_ requests: [UNNotificationRequest], completion: @escaping (Bool) -> Void) {
        let group = DispatchGroup()
        for request in requests {
            group.enter()
            center.add(request) { _ in group.leave() }
        }
        group.notify(queue: .main) {
            self.center.getPendingNotificationRequests { actual in
                let ids = Set(actual.map(\.identifier).filter { $0.hasPrefix(self.prefix) })
                completion(ids == Set(requests.map(\.identifier)))
            }
        }
    }
}
