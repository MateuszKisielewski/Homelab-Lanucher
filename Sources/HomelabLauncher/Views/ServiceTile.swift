import SwiftUI

struct ServiceIcon: View {
    let symbol: String
    let color: ServiceColor
    var size: CGFloat = 52

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(color.background)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.42, weight: .medium))
                    .foregroundStyle(color.tint)
            }
    }
}

struct StatusDot: View {
    let status: ServiceStatus
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(Theme.color(for: status))
            .frame(width: size, height: size)
            .accessibilityLabel(label)
    }

    private var label: String {
        switch status {
        case .online: tr("Responding", "Odpowiada")
        case .offline: tr("Not responding", "Nie odpowiada")
        case .unknown: tr("Checking", "Sprawdzanie")
        }
    }
}

struct ServiceTile: View {
    @Environment(AppModel.self) private var model
    let service: Service
    let status: ServiceStatus

    @ViewState private var isHovering = false

    var body: some View {
        Button {
            model.open(service)
        } label: {
            VStack(spacing: 0) {
                ServiceIcon(symbol: service.symbol, color: service.color)
                    .padding(.bottom, 12)

                Text(service.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .padding(.bottom, 5)

                HStack(spacing: 6) {
                    StatusDot(status: status)
                    Text(service.displayHost)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 120)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isHovering ? Theme.tileHover : Theme.tile)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isHovering ? Theme.tileBorderHover : Theme.tileBorder, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .help(service.url?.absoluteString ?? service.address)
        .contextMenu {
            Button(tr("Open in Browser", "Otwórz w przeglądarce")) { model.open(service) }
            Button(tr("Copy Address", "Kopiuj adres")) { model.copyAddress(service) }
            Divider()
            Button(tr("Edit…", "Edytuj…")) { model.editor = .edit(service) }
            Button(tr("Delete…", "Usuń…"), role: .destructive) { model.confirmDelete(service) }
        }
    }
}

struct AddTile: View {
    let action: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .light))
                Text(tr("Add", "Dodaj"))
                    .font(.system(size: 14, weight: .medium))
            }
            .foregroundStyle(isHovering ? .primary : .secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 120)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isHovering ? Theme.tileHover : .clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.tileBorderHover, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .help(tr("Add service", "Dodaj usługę"))
    }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}
