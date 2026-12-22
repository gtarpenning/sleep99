import SwiftUI

#if DEBUG
#Preview("Dashboard") {
    let container = AppContainer.mock()
    return SleepDashboardView(viewModel: container.dashboardViewModel)
        .environment(container)
        .colorScheme(.dark)
}
#endif

struct SleepDashboardView: View {
    let viewModel: DashboardViewModel
    @Environment(AppContainer.self) private var container
    @Environment(\.openURL) private var openURL
    @State private var showsAlcoholSheet = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.authorizationState == .authorized {
                    ScrollView {
                        HomeContentView(
                            viewModel: viewModel,
                            tagStore: container.tagStore,
                            ratingStore: container.subjectiveRatingStore,
                            onShiftDay: viewModel.shiftDay,
                            onAlcoholTap: { showsAlcoholSheet = true }
                        )
                    }
                    .scrollIndicators(.hidden)
                } else {
                    HealthAccessFullScreenView(
                        authorizationState: viewModel.authorizationState,
                        requestAccess: { Task { await viewModel.requestHealthAccess() } },
                        openSettings: {
                            guard let url = URL(string: "x-apple-health://") else { return }
                            openURL(url)
                        }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DS.bg)
            .navigationTitle("Sleep")
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: HomeRoute.self) { route in
                HomeDestinationView(route: route, viewModel: viewModel, insights: container.insightsViewModel)
                    .toolbarColorScheme(.dark, for: .navigationBar)
            }
        }
        .sheet(isPresented: $showsAlcoholSheet) {
            if let result = viewModel.alcoholResult {
                AlcoholDetailSheet(
                    result: result,
                    date: viewModel.selectedDate,
                    confirmed: viewModel.alcoholConfirmed,
                    onConfirm: { viewModel.confirmAlcohol($0) }
                )
            }
        }
    }
}
