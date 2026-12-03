import SwiftUI

/// One line in the permissions list: icon, name, explanation, and trailing actions.
struct PermissionRow<Actions: View>: View {
    let title: String
    let detail: String
    let status: PermissionStatus?
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            statusIcon.frame(width: 18).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            HStack { actions() }
        }
    }

    @ViewBuilder private var statusIcon: some View {
        switch status {
        case .granted: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .denied: Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        case .notDetermined: Image(systemName: "circle.dashed").foregroundStyle(.secondary)
        case nil: Image(systemName: "info.circle").foregroundStyle(.secondary)
        }
    }
}
