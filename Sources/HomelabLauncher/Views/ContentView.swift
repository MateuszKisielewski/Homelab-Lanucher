import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @ViewState private var query = ""
    @ViewState private var selectedCategory: String?
    @FocusState private var searchFocused: Bool

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: 4)

    private var filteredServices: [Service] {
        model.store.services.filter { service in
            let matchesCategory = selectedCategory == nil || service.category == selectedCategory
            let q = query.trimmingCharacters(in: .whitespaces)
            let matchesQuery = q.isEmpty
                || service.name.localizedStandardContains(q)
                || service.address.localizedStandardContains(q)
                || service.category.localizedStandardContains(q)
            return matchesCategory && matchesQuery
        }
    }

    var body: some View {
        @Bindable var model = model

        VStack(spacing: 0) {
            HStack(spacing: 16) {
                SearchField(text: $query, isFocused: $searchFocused)
                CategoryFilterBar(categories: model.store.categories, selection: $selectedCategory)
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            .padding(.bottom, 4)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(filteredServices) { service in
                        ServiceTile(service: service, status: model.monitor.status(for: service))
                    }
                    AddTile { model.editor = .new }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)

                if filteredServices.isEmpty && !query.isEmpty {
                    Text(tr("No services matching “\(query)”", "Brak usług pasujących do „\(query)”"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 20)
                }
            }
            .pullToRefresh {
                await model.refreshNow()
            }
        }
        .background(Theme.windowBackground)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Homelab")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    model.editor = .new
                } label: {
                    Image(systemName: "plus")
                }
                .help(tr("Add service (⌘N)", "Dodaj usługę (⌘N)"))

                SettingsLink {
                    Image(systemName: "gearshape")
                }
                .help(tr("Settings (⌘,)", "Ustawienia (⌘,)"))
            }
        }
        .toolbar(removing: .title)
        .onAppear { DockVisibility.mainWindowDidAppear() }
        .onDisappear { DockVisibility.mainWindowDidDisappear() }
        .sheet(item: $model.editor) { target in
            ServiceEditorView(target: target)
                .environment(model)
        }
        .onChange(of: model.store.categories) { _, categories in
            if let selected = selectedCategory, !categories.contains(selected) {
                selectedCategory = nil
            }
        }
        .background {
            Button("") { searchFocused = true }
                .keyboardShortcut("f")
                .hidden()
        }
    }
}
