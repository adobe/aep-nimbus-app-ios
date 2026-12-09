//
//  FoodDeliveryDemoView.swift
//  Nimbus
//
//  Developer screen for the journey-driven food-delivery Live Activity.
//  - Start locally: the "local start" case — the app starts the activity, the AJO
//    journey then updates and ends it using the Live Activity ID shown here.
//    (For a remote start the journey sends a push-to-start; nothing to do here.)
//  - Mirrors every content-state change, local or pushed by AJO.
//  - Rehearse: step through the journey offline, without AJO.
//

import SwiftUI

struct FoodDeliveryDemoView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var snapshot: FoodDeliverySnapshot?
    @State private var liveActivityID = Self.newLiveActivityID()
    @State private var restaurantName = "Pizza Hut"
    @State private var orderNumber = "4821"
    @State private var startError: String?

    var body: some View {
        Form {
            if let snapshot {
                Section {
                    FoodDeliveryStatusCard(snapshot: snapshot)
                        .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                    LabeledContent("Live Activity ID") {
                        Text(snapshot.liveActivityID)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                    }
                    Button("Copy Live Activity ID", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = snapshot.liveActivityID
                    }
                } header: {
                    Text("Live")
                } footer: {
                    Text("Updates here and on the Lock Screen whenever the journey pushes a new content state.")
                }
                rehearseSection(snapshot)
            } else {
                startSection
            }
            payloadSection
        }
        .navigationTitle("Food Delivery")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            for await next in env.foodDelivery.updates() {
                snapshot = next
            }
        }
        .alert("Couldn't start the Live Activity", isPresented: Binding(
            get: { startError != nil },
            set: { if !$0 { startError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(startError ?? "")
        }
    }

    // MARK: Start

    private var startSection: some View {
        Section {
            TextField("Live Activity ID", text: $liveActivityID)
                .font(.body.monospaced())
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Restaurant", text: $restaurantName)
            TextField("Order number", text: $orderNumber)
                .keyboardType(.numberPad)
            Button("Start Live Activity", systemImage: "play.fill") {
                Task { await start() }
            }
            .disabled(liveActivityID.trimmed.isEmpty || restaurantName.trimmed.isEmpty)
        } header: {
            Text("Local start")
        } footer: {
            Text("Starts the activity on this device. The journey then updates and ends it using this Live Activity ID. For a remote start the journey sends a push-to-start instead.")
        }
    }

    private func start() async {
        do {
            try await env.foodDelivery.start(
                liveActivityID: liveActivityID.trimmed,
                restaurantName: restaurantName.trimmed,
                orderNumber: orderNumber.trimmed.isEmpty ? nil : orderNumber.trimmed,
                initialState: .init(
                    orderStatus: DeliveryStage.ordered.label,
                    eta: .at(Date().addingTimeInterval(35 * 60)),
                    currentStatus: DeliveryTimeliness.onTime.label
                )
            )
            liveActivityID = Self.newLiveActivityID() // ready for the next order
        } catch {
            startError = error.localizedDescription
        }
    }

    // MARK: Rehearse (offline)

    private func rehearseSection(_ snapshot: FoodDeliverySnapshot) -> some View {
        let state = snapshot.state
        let next = DeliveryStage(rawValue: state.stage.rawValue + 1)

        return Section {
            if let next, !state.isDelivered {
                Button("Next: \(next.label)", systemImage: "arrow.right.circle.fill") {
                    Task { await advance(to: next, from: state) }
                }
            }
            Picker("Current status", selection: Binding(
                get: { state.timeliness ?? .onTime },
                set: { newValue in Task { await setTimeliness(newValue, from: state) } }
            )) {
                ForEach(DeliveryTimeliness.allCases, id: \.self) { timeliness in
                    Text(timeliness.label).tag(timeliness)
                }
            }
            .pickerStyle(.segmented)
            .disabled(state.isDelivered)
            HStack {
                Text("ETA")
                Spacer()
                Button("−5 min") { Task { await shiftETA(by: -5, from: state) } }
                Button("+5 min") { Task { await shiftETA(by: 5, from: state) } }
            }
            .buttonStyle(.bordered)
            .disabled(state.isDelivered)
            Button("End Live Activity", systemImage: "xmark.circle.fill", role: .destructive) {
                Task { await env.foodDelivery.end(finalState: nil) }
            }
        } header: {
            Text("Rehearse without AJO")
        } footer: {
            Text("Local updates use the same content-state fields the journey sends.")
        }
    }

    private func advance(to next: DeliveryStage, from state: FoodDeliveryLiveActivityAttributes.ContentState) async {
        var updated = state
        updated.orderStatus = next.label
        if next == .delivered {
            updated.eta = nil
            await env.foodDelivery.end(finalState: updated)
        } else {
            await env.foodDelivery.update(updated)
        }
    }

    private func setTimeliness(
        _ timeliness: DeliveryTimeliness,
        from state: FoodDeliveryLiveActivityAttributes.ContentState
    ) async {
        var updated = state
        updated.currentStatus = timeliness.label
        await env.foodDelivery.update(updated)
    }

    private func shiftETA(by minutes: Double, from state: FoodDeliveryLiveActivityAttributes.ContentState) async {
        var updated = state
        let base = max(state.eta?.date ?? Date(), Date())
        updated.eta = .at(max(base.addingTimeInterval(minutes * 60), Date().addingTimeInterval(60)))
        await env.foodDelivery.update(updated)
    }

    // MARK: Payload reference

    private var payloadSection: some View {
        Section {
            Text(Self.payloadExample)
                .font(.caption.monospaced())
                .textSelection(.enabled)
        } header: {
            Text("Journey payload (aps)")
        } footer: {
            Text("eta: epoch seconds for a live countdown (minutes or text also work). orderStatus: Ordered, Order Accepted, Preparing, On the Way, Delivered. currentStatus: Arriving Early, On time, Delayed.")
        }
    }

    private static let payloadExample = """
    "attributes-type": "FoodDeliveryLiveActivityAttributes",
    "attributes": {
      "liveActivityData": { "liveActivityID": "<id>" },
      "restaurantName": "Pizza Hut", "orderNumber": "4821"
    },
    "content-state": {
      "orderStatus": "On the Way",
      "eta": 1796400600,
      "currentStatus": "Delayed"
    }
    """

    private static func newLiveActivityID() -> String {
        "fd-\(Int.random(in: 1000...9999))"
    }
}

// MARK: - In-app card

/// The Lock Screen layout in system colors, built from the same components.
private struct FoodDeliveryStatusCard: View {
    let snapshot: FoodDeliverySnapshot

    var body: some View {
        let state = snapshot.state
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "fork.knife.circle.fill")
                    .foregroundStyle(DeliveryPalette.accent(delivered: state.isDelivered))
                Text(snapshot.restaurantName)
                    .font(.subheadline.weight(.semibold))
                if let orderNumber = snapshot.orderNumber {
                    Text("#\(orderNumber)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if let timeliness = state.timeliness, !state.isDelivered {
                    DeliveryStatusPill(timeliness: timeliness)
                }
            }
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.headline)
                        .font(.title3.weight(.bold))
                    Text(state.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                DeliveryETAView(eta: state.eta, delivered: state.isDelivered, palette: .adaptive)
            }
            DeliveryProgressView(stage: state.stage, delivered: state.isDelivered, palette: .adaptive)
        }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
