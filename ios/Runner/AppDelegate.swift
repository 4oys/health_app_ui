import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let reminderSettingsKey = "anvia.reminders.enabled"
  private let scheduleKey = "anvia.reminders.schedule"
  private let maxReminders = 8
  private let defaultSchedule: [[String: Any]] = [
    ["type": "water", "hour": 11, "minute": 0, "days": Array(1...7)],
    ["type": "water", "hour": 16, "minute": 0, "days": Array(1...7)],
    ["type": "weight", "hour": 8, "minute": 0, "days": Array(1...7)]
  ]

  private var reminderSchedule: [[String: Any]] {
    UserDefaults.standard.array(forKey: scheduleKey) as? [[String: Any]] ?? defaultSchedule
  }

  private var reminderIDs: [String] {
    ["anvia.weight", "anvia.water.am", "anvia.water.pm"] +
      (0..<maxReminders).flatMap { index in (1...7).map { "anvia.reminder.\(index).\($0)" } }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "anvia/device", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterError(code: "unavailable", message: nil, details: nil))
        return
      }
      switch call.method {
      case "reminderSchedule":
        result(self.reminderSchedule)
      case "saveReminderSchedule":
        let args = call.arguments as? [String: Any]
        self.saveReminderSchedule(args?["entries"] as? [[String: Any]], result: result)
      case "remindersEnabled":
        let preferences = UserDefaults.standard.bool(forKey: self.reminderSettingsKey)
        UNUserNotificationCenter.current().getNotificationSettings { settings in
          let enabled = preferences && self.allowsNotifications(settings.authorizationStatus)
          DispatchQueue.main.async { result(enabled) }
        }
      case "setRemindersEnabled":
        let args = call.arguments as? [String: Any]
        self.setRemindersEnabled(args?["enabled"] as? Bool == true, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func allowsNotifications(_ status: UNAuthorizationStatus) -> Bool {
    status == .authorized || status == .provisional
  }

  private func setRemindersEnabled(_ enabled: Bool, result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    let ids = reminderIDs
    guard enabled else {
      center.removePendingNotificationRequests(withIdentifiers: ids)
      center.removeDeliveredNotifications(withIdentifiers: ids)
      UserDefaults.standard.set(false, forKey: reminderSettingsKey)
      result(false)
      return
    }
    center.requestAuthorization(options: [.alert, .sound]) { granted, error in
      if let error {
        DispatchQueue.main.async {
          result(FlutterError(code: "notification_permission", message: error.localizedDescription, details: nil))
        }
        return
      }
      guard granted else {
        DispatchQueue.main.async { result(false) }
        return
      }
      self.replaceReminders(self.reminderSchedule, center: center) { error in
        DispatchQueue.main.async {
          if let error {
            center.removePendingNotificationRequests(withIdentifiers: ids)
            UserDefaults.standard.set(false, forKey: self.reminderSettingsKey)
            result(FlutterError(code: "notification_schedule", message: error.localizedDescription, details: nil))
          } else {
            UserDefaults.standard.set(true, forKey: self.reminderSettingsKey)
            result(true)
          }
        }
      }
    }
  }

  private func saveReminderSchedule(_ entries: [[String: Any]]?, result: @escaping FlutterResult) {
    guard let entries, entries.count <= maxReminders, entries.allSatisfy({ entry in
      guard let type = entry["type"] as? String, ["water", "weight"].contains(type),
            let hour = entry["hour"] as? Int, (0...23).contains(hour),
            let minute = entry["minute"] as? Int, (0...59).contains(minute),
            let days = entry["days"] as? [Int], !days.isEmpty,
            days.allSatisfy({ (1...7).contains($0) }) else { return false }
      return true
    }) else {
      result(FlutterError(code: "invalid_schedule", message: nil, details: nil))
      return
    }

    let preferences = UserDefaults.standard
    guard preferences.bool(forKey: reminderSettingsKey) else {
      preferences.set(entries, forKey: scheduleKey)
      result(nil)
      return
    }
    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      guard self.allowsNotifications(settings.authorizationStatus) else {
        DispatchQueue.main.async {
          preferences.set(entries, forKey: self.scheduleKey)
          result(nil)
        }
        return
      }
      self.replaceReminders(entries, center: center) { error in
        if let error {
          self.replaceReminders(self.reminderSchedule, center: center) { _ in
            DispatchQueue.main.async {
              result(FlutterError(code: "notification_schedule", message: error.localizedDescription, details: nil))
            }
          }
        } else {
          DispatchQueue.main.async {
            preferences.set(entries, forKey: self.scheduleKey)
            result(nil)
          }
        }
      }
    }
  }

  private func replaceReminders(
    _ entries: [[String: Any]], center: UNUserNotificationCenter, completion: @escaping (Error?) -> Void
  ) {
    center.removePendingNotificationRequests(withIdentifiers: reminderIDs)
    let requests = entries.enumerated().flatMap { index, entry -> [UNNotificationRequest] in
      guard let hour = entry["hour"] as? Int, let minute = entry["minute"] as? Int,
            let days = entry["days"] as? [Int] else { return [] }
      let water = entry["type"] as? String == "water"
      let content = UNMutableNotificationContent()
      content.title = water ? "Вода за день" : "Запись веса"
      content.body = water ? "Запишите выпитую воду в ANVIA."
        : "Если сегодня взвешивались, сохраните результат в ANVIA."
      content.sound = .default

      return Set(days).map { day in
        let date = DateComponents(hour: hour, minute: minute, weekday: day % 7 + 1)
        let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
        return UNNotificationRequest(
          identifier: "anvia.reminder.\(index).\(day)", content: content, trigger: trigger
        )
      }
    }
    scheduleReminders(requests[...], center: center, completion: completion)
  }

  private func scheduleReminders(
    _ requests: ArraySlice<UNNotificationRequest>,
    center: UNUserNotificationCenter,
    completion: @escaping (Error?) -> Void
  ) {
    guard let request = requests.first else {
      completion(nil)
      return
    }
    center.add(request) { error in
      if let error {
        completion(error)
      } else {
        self.scheduleReminders(requests.dropFirst(), center: center, completion: completion)
      }
    }
  }
}
