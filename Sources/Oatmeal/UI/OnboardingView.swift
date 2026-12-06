import SwiftUI

/// First-run flow: a consent notice with the audio retention choice, then permissions.
struct OnboardingView: View {
    private enum Step { case consent, permissions }

    @State private var retention: AudioRetention
    @State private var step: Step = .consent
    let permissions: PermissionsModel
    let onContinue: (AudioRetention) -> Void
    let onCancel: () -> Void

    init(
        initial: AudioRetention, permissions: PermissionsModel, onContinue: @escaping (AudioRetention) -> Void,
        onCancel: @escaping () -> Void
    ) {
        _retention = State(initialValue: initial)
        self.permissions = permissions
        self.onContinue = onContinue
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch step {
            case .consent: consent
            case .permissions: permissionsStep
            }
        }
        .padding(24)
        .frame(width: 520)
    }

    private var consent: some View {
        Group {
            Label("Before you record", systemImage: "record.circle")
                .font(.title2.weight(.semibold))
            Text(
                "\(AppInfo.name) records your microphone and your Mac's system audio and transcribes both on this Mac. "
                    + "You are responsible for getting consent from everyone on the call, and for following the recording "
                    + "laws that apply to you. A red recording icon shows in the menu bar while capturing.")
            VStack(alignment: .leading, spacing: 6) {
                Text("Keep meeting audio").font(.headline)
                Picker("Keep meeting audio", selection: $retention) {
                    ForEach(AudioRetention.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
                Text("The transcript and your notes are always kept. You can change this later in the sidebar.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction)
                Button("I understand, continue") { step = .permissions }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var permissionsStep: some View {
        Group {
            Label("Permissions", systemImage: "lock.shield")
                .font(.title2.weight(.semibold))
            Text("You can set these up now or later. Anything you skip is requested when it is first needed.")
                .foregroundStyle(.secondary)
            PermissionsView(model: permissions)
            HStack {
                Button("Back") { step = .consent }
                Spacer()
                Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction)
                Button("Start recording") { onContinue(retention) }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}
