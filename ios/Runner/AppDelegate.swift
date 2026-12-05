import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let reminderSettingsKey = "anvia.reminders.enabled"
  private let reminders = [
    ("anvia.weight", 8, "Запись веса", "Если сегодня взвешивались, сохраните результат в ANVIA."),
    ("anvia.water.am", 11, "Вода за день", "Если уже пили воду, запишите объём в ANVIA."),
    ("anvia.water.pm", 16, "Вода за день", "Загляните в трекер воды и обновите записи.")
  ]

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
    let ids = reminders.map { $0.0 }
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
      self.scheduleReminder(at: 0, center: center) { error in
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

  private func scheduleReminder(
    at index: Int, center: UNUserNotificationCenter, completion: @escaping (Error?) -> Void
  ) {
    guard index < reminders.count else {
      completion(nil)
      return
    }
    let (id, hour, title, body) = reminders[index]
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    let time = DateComponents(hour: hour, minute: 0)
    let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
    center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger)) { error in
      if let error {
        completion(error)
      } else {
        self.scheduleReminder(at: index + 1, center: center, completion: completion)
      }
    }
  }
}
