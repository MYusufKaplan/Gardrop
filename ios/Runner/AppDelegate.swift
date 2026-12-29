import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let remindersChannelName = "app.ruella.mobile/reminders"
  private let morningReminderIdentifier = "ruella_morning_looks"
  private let morningReminderTitle = "Günaydın — Ruella"
  private let morningReminderBody = "Bugünün havasına göre 3 hazır kombinin atölyede bekliyor"

  private var remindersChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(
      name: remindersChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      self.handleRemindersCall(call, result: result)
    }
    remindersChannel = channel
  }

  private func handleRemindersCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "scheduleMorning":
      let args = call.arguments as? [String: Any]
      let rawHour = (args?["hour"] as? NSNumber)?.intValue ?? 8
      let rawMinute = (args?["minute"] as? NSNumber)?.intValue ?? 0
      let hour = min(max(rawHour, 0), 23)
      let minute = min(max(rawMinute, 0), 59)
      scheduleMorningReminder(hour: hour, minute: minute, result: result)
    case "cancelMorning":
      cancelMorningReminder(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func scheduleMorningReminder(
    hour: Int,
    minute: Int,
    result: @escaping FlutterResult
  ) {
    let center = UNUserNotificationCenter.current()
    center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, error in
      guard let self = self else {
        DispatchQueue.main.async { result(false) }
        return
      }
      guard granted, error == nil else {
        DispatchQueue.main.async { result(false) }
        return
      }

      center.removePendingNotificationRequests(withIdentifiers: [self.morningReminderIdentifier])

      let content = UNMutableNotificationContent()
      content.title = self.morningReminderTitle
      content.body = self.morningReminderBody
      content.sound = .default

      var dateComponents = DateComponents()
      dateComponents.hour = hour
      dateComponents.minute = minute
      let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)

      let request = UNNotificationRequest(
        identifier: self.morningReminderIdentifier,
        content: content,
        trigger: trigger
      )
      center.add(request) { addError in
        DispatchQueue.main.async {
          result(addError == nil)
        }
      }
    }
  }

  private func cancelMorningReminder(result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [morningReminderIdentifier])
    center.removeDeliveredNotifications(withIdentifiers: [morningReminderIdentifier])
    result(true)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if notification.request.identifier == morningReminderIdentifier {
      completionHandler([.banner, .list, .sound])
      return
    }
    super.userNotificationCenter(
      center,
      willPresent: notification,
      withCompletionHandler: completionHandler
    )
  }
}
