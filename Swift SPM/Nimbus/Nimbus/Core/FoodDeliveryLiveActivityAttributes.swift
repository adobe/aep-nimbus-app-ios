//
//  FoodDeliveryLiveActivityAttributes.swift
//  Nimbus
//
//  Shared Live Activity type for the journey-driven food-delivery demo — compiled
//  into BOTH the app target and the OrderActivityWidget extension (membership
//  exception in the project). An AJO journey drives it remotely:
//
//    start (push-to-start)
//      "attributes-type": "FoodDeliveryLiveActivityAttributes",
//      "attributes": { "liveActivityData": { "liveActivityID": "<id>" },
//                      "restaurantName": "Pizza Hut", "orderNumber": "4821" },
//      "content-state": { "orderStatus": "Ordered", "eta": 1796400000, "currentStatus": "On time" }
//
//    update / end
//      "content-state": { "orderStatus": "On the Way", "eta": 1796400600, "currentStatus": "Delayed" }
//
//  Model types are `nonisolated`: the app target defaults to MainActor isolation, the
//  widget does not, and ActivityKit decodes content states off the main actor.
//
//  iOS silently drops a content-state it cannot decode, so decoding is tolerant:
//    orderStatus    "Ordered" | "Order Accepted" | "Preparing" | "On the Way" | "Delivered"
//                   (case, spaces, "_" and "-" are ignored; unknown values are shown as sent)
//    currentStatus  "Arriving Early" | "On time" | "Delayed"  (optional)
//    eta            epoch seconds or ms / ISO-8601 → live countdown; small number → minutes; text → shown as is
//  Start attributes: orderNumber may be a string or a number; restaurantName is optional.
//

import ActivityKit
import AEPMessagingLiveActivity
import SwiftUI

// MARK: - Activity attributes

nonisolated struct FoodDeliveryLiveActivityAttributes: LiveActivityAttributes {
    /// Required by AEPMessagingLiveActivity — ties the activity to an AJO liveActivityID.
    var liveActivityData: LiveActivityData

    // Static attributes (fixed for the activity's life).
    var restaurantName: String
    var orderNumber: String?

    // Dynamic state pushed by the journey's Live Activity nodes.
    struct ContentState: Codable, Hashable {
        var orderStatus: String
        var eta: DeliveryETA?
        var currentStatus: String?

        /// Progress position; an unrecognised status keeps the tracker at the first step.
        var stage: DeliveryStage { DeliveryStage(orderStatus) ?? .ordered }
        var timeliness: DeliveryTimeliness? { currentStatus.flatMap(DeliveryTimeliness.init) }
        var isDelivered: Bool { DeliveryStage(orderStatus) == .delivered }

        /// Headline shown on the Lock Screen / Dynamic Island.
        var headline: String { DeliveryStage(orderStatus)?.headline ?? orderStatus }

        /// One-line detail: delays and early arrivals take precedence over the step description.
        var detail: String {
            if isDelivered { return DeliveryStage.delivered.detail }
            switch timeliness {
            case .delayed: return "Running late, sorry! We're on it."
            case .early:   return "Good news, you're ahead of schedule."
            case .onTime, nil: return stage.detail
            }
        }
    }
}

// Push-to-start attributes are mapped from journey/event fields: accept a numeric order number and a missing
// restaurant name instead of failing the decode (iOS drops a start it cannot decode, without any error).
nonisolated extension FoodDeliveryLiveActivityAttributes {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        liveActivityData = try container.decode(LiveActivityData.self, forKey: .liveActivityData)
        restaurantName = (try? container.decodeIfPresent(String.self, forKey: .restaurantName)) ?? "Your order"
        if let number = try? container.decodeIfPresent(Int.self, forKey: .orderNumber) {
            orderNumber = String(number)
        } else {
            orderNumber = try? container.decodeIfPresent(String.self, forKey: .orderNumber)
        }
    }
}

// Lets the Assurance Live Activity plugin validate this schema and trigger test
// start / update / end without hand-built payloads.
nonisolated extension FoodDeliveryLiveActivityAttributes: LiveActivityAssuranceDebuggable {
    static func getDebugInfo() -> (attributes: Self, state: ContentState) {
        (
            FoodDeliveryLiveActivityAttributes(
                liveActivityData: LiveActivityData(liveActivityID: "food-delivery-debug"),
                restaurantName: "Pizza Hut",
                orderNumber: "4821"
            ),
            ContentState(orderStatus: "Preparing", eta: .at(Date().addingTimeInterval(20 * 60)), currentStatus: "On time")
        )
    }
}

// MARK: - Order status

/// The five delivery steps, in order. `label` is the exact `orderStatus` value the journey sends.
nonisolated enum DeliveryStage: Int, CaseIterable, Hashable {
    case ordered, accepted, preparing, onTheWay, delivered

    init?(_ raw: String) {
        switch raw.matchKey {
        case "ordered", "orderplaced", "placed":                  self = .ordered
        case "orderaccepted", "accepted":                         self = .accepted
        case "preparing", "inpreparation", "cooking":             self = .preparing
        case "ontheway", "outfordelivery", "enroute", "pickedup": self = .onTheWay
        case "delivered", "completed":                            self = .delivered
        default: return nil
        }
    }

    var label: String {
        switch self {
        case .ordered:   return "Ordered"
        case .accepted:  return "Order Accepted"
        case .preparing: return "Preparing"
        case .onTheWay:  return "On the Way"
        case .delivered: return "Delivered"
        }
    }

    /// Short label under the progress tracker.
    var trackerLabel: String {
        switch self {
        case .ordered:   return "Ordered"
        case .accepted:  return "Accepted"
        case .preparing: return "Preparing"
        case .onTheWay:  return "On the way"
        case .delivered: return "Delivered"
        }
    }

    var headline: String {
        switch self {
        case .ordered:   return "Order placed"
        case .accepted:  return "Order accepted"
        case .preparing: return "Preparing your food"
        case .onTheWay:  return "On the way"
        case .delivered: return "Delivered"
        }
    }

    var detail: String {
        switch self {
        case .ordered:   return "Waiting for the restaurant to confirm."
        case .accepted:  return "The restaurant has your order."
        case .preparing: return "The kitchen is cooking it up."
        case .onTheWay:  return "Your rider is heading to you."
        case .delivered: return "Enjoy your meal!"
        }
    }

    var systemImage: String {
        switch self {
        case .ordered:   return "bag.fill"
        case .accepted:  return "checkmark.seal.fill"
        case .preparing: return "frying.pan.fill"
        case .onTheWay:  return "scooter"
        case .delivered: return "takeoutbag.and.cup.and.straw.fill"
        }
    }
}

// MARK: - Timeliness

/// `currentStatus` values; `label` is the exact value the journey sends.
nonisolated enum DeliveryTimeliness: CaseIterable, Hashable {
    case early, onTime, delayed

    init?(_ raw: String) {
        switch raw.matchKey {
        case "arrivingearly", "early", "aheadofschedule": self = .early
        case "ontime", "ontrack":                          self = .onTime
        case "delayed", "late", "runninglate":             self = .delayed
        default: return nil
        }
    }

    var label: String {
        switch self {
        case .early:   return "Arriving Early"
        case .onTime:  return "On time"
        case .delayed: return "Delayed"
        }
    }

    var systemImage: String {
        switch self {
        case .early:   return "hare.fill"
        case .onTime:  return "checkmark.circle.fill"
        case .delayed: return "exclamationmark.triangle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .early:   return .mint
        case .onTime:  return .green
        case .delayed: return .red
        }
    }
}

// MARK: - ETA

/// Tolerant ETA. Encodes back to the same JSON shape it was decoded from, so the
/// value survives ActivityKit's encode / decode round trips unchanged.
nonisolated enum DeliveryETA: Codable, Hashable {
    /// Absolute arrival time → live countdown + clock time.
    case at(Date)
    /// Minutes, exactly as sent (no countdown: there is no stable reference time).
    case minutes(Int)
    /// Free text such as "7:45 PM" or "Soon".
    case text(String)

    var date: Date? {
        if case .at(let date) = self { return date }
        return nil
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self) {
            self = Self.from(number)
            return
        }
        let text = try container.decode(String.self).trimmingCharacters(in: .whitespaces)
        if let number = Double(text) {
            self = Self.from(number)
        } else if let date = Self.iso8601(text) {
            self = Self.arrival(epochSeconds: date.timeIntervalSince1970)
        } else {
            self = .text(text)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .at(let date):      try container.encode(date.timeIntervalSince1970.rounded())
        case .minutes(let mins): try container.encode(mins)
        case .text(let text):    try container.encode(text)
        }
    }

    private static func from(_ number: Double) -> DeliveryETA {
        switch number {
        case 100_000_000_000...: return arrival(epochSeconds: number / 1000) // epoch milliseconds
        case 1_000_000_000...:   return arrival(epochSeconds: number)        // epoch seconds
        default:                 return .minutes(max(0, Int(number.rounded())))
        }
    }

    /// Whole seconds, so an absolute ETA re-encodes to exactly the value it was decoded from.
    private static func arrival(epochSeconds: Double) -> DeliveryETA {
        .at(Date(timeIntervalSince1970: epochSeconds.rounded()))
    }

    private static func iso8601(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: text)
    }
}

nonisolated private extension String {
    /// "On the Way", "ON_THE_WAY" and "on-the-way" all become "ontheway".
    var matchKey: String { lowercased().filter { $0.isLetter || $0.isNumber } }
}
