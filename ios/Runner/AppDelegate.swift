import EventKit
import EventKitUI
import Flutter
import UIKit
import UserNotifications
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, EKEventEditViewDelegate, UNUserNotificationCenterDelegate {
  private let calendarChannel = "mindflow/calendar_handoff"
  private let notificationChannelName = "mindflow/ai_notifications"
  private let reminderChannelName = "mindflow/reminder_notifications"
  private let shareChannelName = "mindflow/platform_share"
  private let notePhotoTextChannelName = "mindflow/note_photo_text_extractor"
  private let eventStore = EKEventStore()
  private var pendingCalendarResult: FlutterResult?
  private var notificationChannel: FlutterMethodChannel?
  private var reminderChannel: FlutterMethodChannel?
  private var initialNotificationPayload: [String: Any]?
  private var initialReminderPayload: [String: Any]?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    UNUserNotificationCenter.current().delegate = self

    if let controller = window?.rootViewController as? FlutterViewController {
      let calendar = FlutterMethodChannel(
        name: calendarChannel,
        binaryMessenger: controller.binaryMessenger
      )
      calendar.setMethodCallHandler { [weak self] call, result in
        guard let self else { return }

        switch call.method {
        case "openCreateEvent":
          self.openCreateEvent(arguments: call.arguments as? [String: Any], result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }

      let notifications = FlutterMethodChannel(
        name: notificationChannelName,
        binaryMessenger: controller.binaryMessenger
      )
      notifications.setMethodCallHandler { [weak self] call, result in
        guard let self else { return }

        switch call.method {
        case "initializeNotifications":
          result(nil)
        case "requestPermissionIfNeeded":
          self.requestNotificationPermission(result: result)
        case "showAiReviewNotification":
          self.showAiReviewNotification(arguments: call.arguments as? [String: Any], result: result)
        case "cancelAiReviewNotification":
          self.cancelAiReviewNotification(arguments: call.arguments as? [String: Any], result: result)
        case "consumeInitialNotificationPayload":
          result(self.initialNotificationPayload)
          self.initialNotificationPayload = nil
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      notificationChannel = notifications

      let reminders = FlutterMethodChannel(
        name: reminderChannelName,
        binaryMessenger: controller.binaryMessenger
      )
      reminders.setMethodCallHandler { [weak self] call, result in
        guard let self else { return }

        switch call.method {
        case "initializeReminders":
          result(nil)
        case "requestPermissionIfNeeded":
          self.requestNotificationPermission(result: result)
        case "replaceReminderSchedules":
          self.replaceReminderSchedules(arguments: call.arguments as? [String: Any], result: result)
        case "consumeInitialReminderPayload":
          result(self.initialReminderPayload)
          self.initialReminderPayload = nil
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      reminderChannel = reminders

      let share = FlutterMethodChannel(
        name: shareChannelName,
        binaryMessenger: controller.binaryMessenger
      )
      share.setMethodCallHandler { [weak self] call, result in
        guard let self else { return }

        switch call.method {
        case "shareFile":
          self.shareFile(arguments: call.arguments as? [String: Any], result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }

      let notePhotoText = FlutterMethodChannel(
        name: notePhotoTextChannelName,
        binaryMessenger: controller.binaryMessenger
      )
      notePhotoText.setMethodCallHandler { [weak self] call, result in
        guard let self else { return }

        switch call.method {
        case "extractTextFromImages":
          self.extractTextFromImages(arguments: call.arguments as? [String: Any], result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func openCreateEvent(arguments: [String: Any]?, result: @escaping FlutterResult) {
    if pendingCalendarResult != nil {
      result(
        FlutterError(
          code: "busy",
          message: "A calendar handoff is already in progress.",
          details: nil
        )
      )
      return
    }

    guard
      let rawTitle = arguments?["title"] as? String,
      !rawTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      result(
        FlutterError(
          code: "invalid_title",
          message: "Event title is required.",
          details: nil
        )
      )
      return
    }

    pendingCalendarResult = result

    requestCalendarAccess { [weak self] granted in
      DispatchQueue.main.async {
        guard let self else { return }
        guard granted else {
          self.completeCalendarHandoff(
            [
              "completed": false,
              "reason": "permission_denied"
            ]
          )
          return
        }

        self.presentCalendarEditor(
          title: rawTitle.trimmingCharacters(in: .whitespacesAndNewlines),
          description: arguments?["description"] as? String,
          startAtMillis: (arguments?["startAtMillis"] as? NSNumber)?.doubleValue,
          endAtMillis: (arguments?["endAtMillis"] as? NSNumber)?.doubleValue,
          isAllDay: (arguments?["isAllDay"] as? NSNumber)?.boolValue ?? false
        )
      }
    }
  }

  private func requestCalendarAccess(completion: @escaping (Bool) -> Void) {
    if #available(iOS 17.0, *) {
      eventStore.requestWriteOnlyAccessToEvents { granted, _ in
        completion(granted)
      }
      return
    }

    eventStore.requestAccess(to: .event) { granted, _ in
      completion(granted)
    }
  }

  private func requestNotificationPermission(result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      switch settings.authorizationStatus {
      case .authorized, .provisional, .ephemeral:
        result(true)
      case .denied:
        result(false)
      case .notDetermined:
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
          result(granted)
        }
      @unknown default:
        result(false)
      }
    }
  }

  private func showAiReviewNotification(
    arguments: [String: Any]?,
    result: @escaping FlutterResult
  ) {
    guard
      let jobId = arguments?["jobId"] as? Int,
      let noteId = arguments?["noteId"] as? Int,
      let noteRevision = arguments?["noteRevision"] as? Int,
      let title = arguments?["title"] as? String,
      !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      result(
        FlutterError(
          code: "invalid_args",
          message: "Notification payload is incomplete.",
          details: nil
        )
      )
      return
    }

    let body = (arguments?["body"] as? String) ?? "AI review is ready."
    let identifier = "ai_review_job_\(jobId)"
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    content.userInfo = [
      "jobId": jobId,
      "noteId": noteId,
      "noteRevision": noteRevision
    ]

    let request = UNNotificationRequest(
      identifier: identifier,
      content: content,
      trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
    )

    UNUserNotificationCenter.current().add(request) { error in
      if let error {
        result(
          FlutterError(
            code: "schedule_failed",
            message: error.localizedDescription,
            details: nil
          )
        )
        return
      }
      result(true)
    }
  }

  private func cancelAiReviewNotification(
    arguments: [String: Any]?,
    result: FlutterResult
  ) {
    guard let jobId = arguments?["jobId"] as? Int else {
      result(
        FlutterError(
          code: "invalid_args",
          message: "A valid jobId is required.",
          details: nil
        )
      )
      return
    }

    let identifier = "ai_review_job_\(jobId)"
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [identifier])
    center.removeDeliveredNotifications(withIdentifiers: [identifier])
    result(true)
  }

  private func replaceReminderSchedules(
    arguments: [String: Any]?,
    result: @escaping FlutterResult
  ) {
    let reminders = (arguments?["reminders"] as? [[String: Any]]) ?? []
    let center = UNUserNotificationCenter.current()

    center.getPendingNotificationRequests { pendingRequests in
      let pendingIds = pendingRequests
        .map(\.identifier)
        .filter { $0.hasPrefix("mindflow_reminder_") }
      center.removePendingNotificationRequests(withIdentifiers: pendingIds)

      center.getDeliveredNotifications { deliveredNotifications in
        let deliveredIds = deliveredNotifications
          .map { $0.request.identifier }
          .filter { $0.hasPrefix("mindflow_reminder_") }
        center.removeDeliveredNotifications(withIdentifiers: deliveredIds)

        let group = DispatchGroup()
        var failed = false
        var errorMessage = ""

        for reminder in reminders {
          guard let request = self.buildReminderRequest(reminder) else { continue }
          group.enter()
          center.add(request) { error in
            if let error {
              failed = true
              errorMessage = error.localizedDescription
            }
            group.leave()
          }
        }

        group.notify(queue: .main) {
          if failed {
            result(
              FlutterError(
                code: "schedule_failed",
                message: errorMessage,
                details: nil
              )
            )
          } else {
            result(true)
          }
        }
      }
    }
  }

  private func buildReminderRequest(_ reminder: [String: Any]) -> UNNotificationRequest? {
    guard
      let rawId = reminder["id"] as? String,
      !rawId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      let routeType = reminder["routeType"] as? String,
      !routeType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      let entityId = (reminder["entityId"] as? NSNumber)?.intValue,
      let title = reminder["title"] as? String,
      !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      let mode = reminder["mode"] as? String
    else {
      return nil
    }

    let identifier = "mindflow_reminder_\(rawId)"
    let content = UNMutableNotificationContent()
    content.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
    content.body = ((reminder["body"] as? String) ?? "Reminder")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    content.sound = .default
    content.userInfo = [
      "routeType": routeType,
      "entityId": entityId
    ]

    switch mode {
    case "one_shot":
      guard let scheduledAtMillis = (reminder["scheduledAtMillis"] as? NSNumber)?.doubleValue else {
        return nil
      }
      let date = Date(timeIntervalSince1970: scheduledAtMillis / 1000.0)
      if date <= Date() {
        return nil
      }
      let components = Calendar.current.dateComponents(
        [.year, .month, .day, .hour, .minute, .second],
        from: date
      )
      return UNNotificationRequest(
        identifier: identifier,
        content: content,
        trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
      )
    case "daily":
      guard
        let hour = (reminder["hour"] as? NSNumber)?.intValue,
        let minute = (reminder["minute"] as? NSNumber)?.intValue
      else {
        return nil
      }
      var components = DateComponents()
      components.hour = hour
      components.minute = minute
      return UNNotificationRequest(
        identifier: identifier,
        content: content,
        trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
      )
    case "weekly":
      guard
        let hour = (reminder["hour"] as? NSNumber)?.intValue,
        let minute = (reminder["minute"] as? NSNumber)?.intValue,
        let weekday = (reminder["weekday"] as? NSNumber)?.intValue
      else {
        return nil
      }
      var components = DateComponents()
      components.weekday = iosWeekday(fromMindFlow: weekday)
      components.hour = hour
      components.minute = minute
      return UNNotificationRequest(
        identifier: identifier,
        content: content,
        trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
      )
    default:
      return nil
    }
  }

  private func iosWeekday(fromMindFlow weekday: Int) -> Int {
    switch weekday {
    case 1:
      return 2
    case 2:
      return 3
    case 3:
      return 4
    case 4:
      return 5
    case 5:
      return 6
    case 6:
      return 7
    case 7:
      return 1
    default:
      return 2
    }
  }

  private func shareFile(arguments: [String: Any]?, result: @escaping FlutterResult) {
    guard
      let filePath = arguments?["filePath"] as? String,
      !filePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      result(
        FlutterError(
          code: "invalid_path",
          message: "File path is required.",
          details: nil
        )
      )
      return
    }

    let fileUrl = URL(fileURLWithPath: filePath)
    guard FileManager.default.fileExists(atPath: fileUrl.path) else {
      result(
        FlutterError(
          code: "missing_file",
          message: "The requested file does not exist.",
          details: nil
        )
      )
      return
    }

    DispatchQueue.main.async {
      let text = arguments?["text"] as? String
      var items: [Any] = [fileUrl]
      if let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        items.insert(text, at: 0)
      }

      let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
      activity.setValue(arguments?["subject"] as? String, forKey: "subject")
      if let presenter = activity.popoverPresentationController,
         let sourceView = self.window?.rootViewController?.view {
        presenter.sourceView = sourceView
        presenter.sourceRect = CGRect(
          x: sourceView.bounds.midX,
          y: sourceView.bounds.midY,
          width: 0,
          height: 0
        )
        presenter.permittedArrowDirections = []
      }

      guard let rootViewController = self.window?.rootViewController else {
        result(
          FlutterError(
            code: "presenter_unavailable",
            message: "Unable to open the share sheet right now.",
            details: nil
          )
        )
        return
      }

      rootViewController.present(activity, animated: true)
      result(true)
    }
  }

  private func extractTextFromImages(
    arguments: [String: Any]?,
    result: @escaping FlutterResult
  ) {
    let paths = ((arguments?["paths"] as? [String]) ?? [])
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }

    if paths.isEmpty {
      result([[String: String]]())
      return
    }

    DispatchQueue.global(qos: .userInitiated).async {
      var extracted = [[String: String]]()

      for path in paths {
        let fileUrl = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: fileUrl.path) else {
          continue
        }

        do {
          let text = try self.recognizeText(from: fileUrl)
          let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
          if trimmed.isEmpty {
            continue
          }
          extracted.append(
            [
              "filePath": path,
              "fileName": fileUrl.lastPathComponent,
              "text": trimmed
            ]
          )
        } catch {
          // Skip unreadable images so one bad attachment does not block OCR
          // for the rest of the note.
          continue
        }
      }

      DispatchQueue.main.async {
        result(extracted)
      }
    }
  }

  private func recognizeText(from fileUrl: URL) throws -> String {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true

    let handler = VNImageRequestHandler(url: fileUrl, options: [:])
    try handler.perform([request])

    let observations = request.results as? [VNRecognizedTextObservation] ?? []
    return observations
      .compactMap { $0.topCandidates(1).first?.string }
      .joined(separator: "\n")
  }

  private func presentCalendarEditor(
    title: String,
    description: String?,
    startAtMillis: Double?,
    endAtMillis: Double?,
    isAllDay: Bool
  ) {
    guard let presenter = window?.rootViewController else {
      completeCalendarHandoff(
        [
          "completed": false,
          "reason": "presenter_unavailable"
        ]
      )
      return
    }

    let startDate = startAtMillis != nil
      ? Date(timeIntervalSince1970: startAtMillis! / 1000.0)
      : Date()
    let rawEndDate = endAtMillis != nil
      ? Date(timeIntervalSince1970: endAtMillis! / 1000.0)
      : startDate.addingTimeInterval(isAllDay ? 86400 : 3600)
    let fallbackEndDate = startDate.addingTimeInterval(isAllDay ? 86400 : 3600)
    let endDate = rawEndDate > startDate ? rawEndDate : fallbackEndDate

    let event = EKEvent(eventStore: eventStore)
    event.title = title
    event.notes = description
    event.startDate = startDate
    event.endDate = endDate
    event.isAllDay = isAllDay

    let editor = EKEventEditViewController()
    editor.eventStore = eventStore
    editor.event = event
    editor.editViewDelegate = self

    presenter.present(editor, animated: true)
  }

  func eventEditViewController(
    _ controller: EKEventEditViewController,
    didCompleteWith action: EKEventEditViewAction
  ) {
    let externalRef = controller.event?.eventIdentifier
    controller.dismiss(animated: true)

    switch action {
    case .saved:
      completeCalendarHandoff(
        [
          "completed": true,
          "externalRef": externalRef as Any
        ]
      )
    case .canceled:
      completeCalendarHandoff(
        [
          "completed": false,
          "reason": "cancelled"
        ]
      )
    case .deleted:
      completeCalendarHandoff(
        [
          "completed": false,
          "reason": "deleted"
        ]
      )
    @unknown default:
      completeCalendarHandoff(
        [
          "completed": false,
          "reason": "unknown"
        ]
      )
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list, .sound])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if let payload = extractNotificationPayload(response.notification.request.content.userInfo) {
      initialNotificationPayload = payload
      notificationChannel?.invokeMethod("onNotificationTapped", arguments: payload)
    }
    if let payload = extractReminderPayload(response.notification.request.content.userInfo) {
      initialReminderPayload = payload
      reminderChannel?.invokeMethod("onReminderTapped", arguments: payload)
    }
    completionHandler()
  }

  private func extractNotificationPayload(_ userInfo: [AnyHashable: Any]) -> [String: Any]? {
    guard
      let jobId = userInfo["jobId"] as? Int,
      let noteId = userInfo["noteId"] as? Int,
      let noteRevision = userInfo["noteRevision"] as? Int
    else {
      return nil
    }
    return [
      "jobId": jobId,
      "noteId": noteId,
      "noteRevision": noteRevision
    ]
  }

  private func extractReminderPayload(_ userInfo: [AnyHashable: Any]) -> [String: Any]? {
    guard
      let routeType = userInfo["routeType"] as? String,
      let entityId = (userInfo["entityId"] as? NSNumber)?.intValue
    else {
      return nil
    }
    return [
      "routeType": routeType,
      "entityId": entityId
    ]
  }

  private func completeCalendarHandoff(_ payload: [String: Any]) {
    let result = pendingCalendarResult
    pendingCalendarResult = nil
    result?(payload)
  }
}
