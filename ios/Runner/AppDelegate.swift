import EventKit
import EventKitUI
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, EKEventEditViewDelegate {
  private let calendarChannel = "mindflow/calendar_handoff"
  private let eventStore = EKEventStore()
  private var pendingCalendarResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: calendarChannel,
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self else { return }

        switch call.method {
        case "openCreateEvent":
          self.openCreateEvent(arguments: call.arguments as? [String: Any], result: result)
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
          endAtMillis: (arguments?["endAtMillis"] as? NSNumber)?.doubleValue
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

  private func presentCalendarEditor(
    title: String,
    description: String?,
    startAtMillis: Double?,
    endAtMillis: Double?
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
      : startDate.addingTimeInterval(3600)
    let endDate = rawEndDate > startDate ? rawEndDate : startDate.addingTimeInterval(3600)

    let event = EKEvent(eventStore: eventStore)
    event.title = title
    event.notes = description
    event.startDate = startDate
    event.endDate = endDate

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

  private func completeCalendarHandoff(_ payload: [String: Any]) {
    let result = pendingCalendarResult
    pendingCalendarResult = nil
    result?(payload)
  }
}
