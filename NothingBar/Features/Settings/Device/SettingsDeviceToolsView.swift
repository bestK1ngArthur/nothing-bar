//
//  SettingsDeviceToolsView.swift
//  NothingBar
//
//  Created by Artem Belkov on 31.07.2025.
//

import Perception
import SwiftNothingEar
import SwiftUI

struct SettingsDeviceToolsView: View {

    @Environment(AppData.self) private var appData

    @State private var showRingBudsAlert = false
    @State private var pendingRingBuds: RingBuds?

    private var deviceState: DeviceState {
        appData.deviceState
    }

    private var nothing: Device {
        appData.nothing
    }

    var body: some View {
        WithPerceptionTracking {
            @Perception.Bindable var bindableDeviceState = deviceState
            let deviceIdentity = deviceState.deviceIdentity
            let isConnected = deviceState.isConnected
            let lowLatency = deviceState.lowLatency
            let inEarDetection = deviceState.inEarDetection
            let model = deviceState.model
            // Ear (note) accepts ring commands without reporting ring state.
            let ringBuds = deviceState.ringBuds ?? (model == .earNote && isConnected
                ? RingBuds(isOn: false, bud: .left)
                : nil)
            let speakerSoundMode = deviceState.speakerSoundMode

            Group {
                SettingsRow(
                    title: "Model and color",
                    description: "Change the saved model selection for this device"
                ) {
                    Button("Change") {
                        appData.requestCurrentDeviceSetup()
                    }
                    .disabled(deviceIdentity == nil)
                }

                if let model, model.supportsLowLatency {
                    SettingsRow(
                        title: "Low lag mode",
                        description: "Minimise latency for an improved gaming experience"
                    ) {
                        Toggle("", isOn: $bindableDeviceState.lowLatency)
                            .onChange(of: lowLatency) { isEnabled in
                                nothing.setLowLatency(isEnabled)
                                AppLogger.settings.uiSettingChanged("Low Latency Mode", value: isEnabled)
                            }
                            .disabled(!isConnected)
                    }
                }

                if let model, model.supportsSpeakerSoundMode {
                    SettingsRow(
                        title: "Night mode",
                        description: "Turns off automatically after 5 hours"
                    ) {
                        Toggle("", isOn: Binding(
                            get: {
                                if case .night = deviceState.speakerSoundMode { return true }
                                return false
                            },
                            set: { setNightMode($0) }
                        ))
                        .disabled(!isConnected || speakerSoundMode == nil)
                    }
                }

                if let model, model.supportsInEarDetection {
                    SettingsRow(
                        title: "Over-ear detection",
                        description: "Automatically play audio when headphones are in and pause when removed"
                    ) {
                        Toggle("", isOn: $bindableDeviceState.inEarDetection)
                            .onChange(of: inEarDetection) { isEnabled in
                                nothing.setInEarDetection(isEnabled)
                                AppLogger.settings.uiSettingChanged("Over-ear Detection", value: isEnabled)
                            }
                            .disabled(!isConnected)
                    }
                }

                if let model,
                   model.supportsRingBuds,
                   let ringBuds {
                    if model.isSpeaker {
                        SettingsRow(
                            title: "Find my speaker",
                            description: "Play a sound to find your speaker"
                        ) {
                            ringButtons(current: ringBuds)
                                .disabled(!isConnected)
                        }
                    } else {
                        SettingsRow(
                            title: "Find my headphones",
                            description: "Trigger a loud sound to find your headphones"
                        ) {
                            ringButtons(current: ringBuds)
                                .disabled(!isConnected)
                        }
                    }
                }
            }
            .onChange(of: isConnected) { _ in
                pendingRingBuds = nil
                showRingBudsAlert = false
            }
        }
        .alert(isPresented: $showRingBudsAlert) {
            Alert(
                title: Text("Volume Warning"),
                message: deviceState.model?.isSpeaker == true
                    ? Text("A loud sound will play from your speaker.")
                    : Text("Your headphones may be in use. Be sure to remove them from your ears before you continue.\n\nA loud sound will be played which could be uncomfortable for anyone who is wearing them."),
                primaryButton: .default(Text("Play")) {
                    if let pendingRingBuds {
                        setRingBuds(pendingRingBuds)
                    }
                },
                secondaryButton: .cancel(Text("Cancel"))
            )
        }
    }

    @ViewBuilder
    private func ringButtons(current: RingBuds) -> some View {
        switch current.bud {
            case .left:
                HStack(spacing: 6) {
                    ringButton(current)
                    ringButton(.init(isOn: false, bud: .right))
                        .disabled(current.isOn)
                }
            case .right:
                HStack(spacing: 6) {
                    ringButton(.init(isOn: false, bud: .left))
                        .disabled(current.isOn)
                    ringButton(current)
                }
            case .unibody:
                ringButton(current)
        }
    }

    @ViewBuilder
    private func ringButton(_ value: RingBuds) -> some View {
        let systemImage = value.isOn ? "stop.fill" : "play.fill"
        Button(value.title, systemImage: systemImage) {
            if value.isOn {
                setRingBuds(.init(isOn: false, bud: value.bud))
            } else {
                pendingRingBuds = .init(isOn: true, bud: value.bud)
                showRingBudsAlert = true
            }
        }
    }

    private func setRingBuds(_ ringBuds: RingBuds) {
        guard deviceState.isConnected else { return }
        deviceState.ringBuds = ringBuds
        nothing.setRingBuds(ringBuds)
    }

    private func setNightMode(_ enabled: Bool) {
        if enabled {
            if let preset = deviceState.eqPreset,
               [.voice, .moreTreble, .moreBass].contains(preset) {
                nothing.setEQPreset(.balanced)
                deviceState.eqPreset = .balanced
            }
            if deviceState.spatialAudioMode != nil && deviceState.spatialAudioMode != .off {
                nothing.setSpatialAudioMode(.off)
                deviceState.spatialAudioMode = .off
            }
        }
        let mode: SpeakerSoundMode = enabled ? .night(autoOffMinutes: 300) : .normal
        nothing.setSpeakerSoundMode(mode)
        deviceState.speakerSoundMode = mode
        AppLogger.settings.uiSettingChanged("Night Mode", value: enabled)
    }
}

private extension DeviceState {

    var isUnibody: Bool {
        switch battery {
            case .budsWithCase:
                return false
            default:
                return true
        }
    }
}

private extension RingBuds {

    var title: String {
        switch (isOn, bud) {
            case (true, .left):
                String(localized: "Stop Left", comment: "Button to stop the left earbud ringing")
            case (true, .right):
                String(localized: "Stop Right", comment: "Button to stop the right earbud ringing")
            case (true, .unibody):
                String(localized: "Stop", comment: "Button to stop the earbuds ringing")
            case (false, .left):
                String(localized: "Play Left", comment: "Button to ring the left earbud to help find it")
            case (false, .right):
                String(localized: "Play Right", comment: "Button to ring the right earbud to help find it")
            case (false, .unibody):
                String(localized: "Play", comment: "Button to ring the earbuds to help find them")
        }
    }
}
