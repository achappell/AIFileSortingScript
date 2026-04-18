import SwiftUI
import Charts

struct ContentView: View {
    @StateObject private var model = LogModel()
    @State private var selectedTab: String? = "Dashboard"
    
    var body: some View {
        NavigationSplitView {
            List(selection: $selectedTab) {
                NavigationLink(value: "Dashboard") {
                    Label("Dashboard", systemImage: "chart.bar.fill")
                }
                
                NavigationLink(value: "History") {
                    Label("History", systemImage: "clock.fill")
                }
            }
            .listStyle(SidebarListStyle())
            .navigationTitle("Sorter")
            .frame(minWidth: 150)
        } detail: {
            if selectedTab == "Dashboard" {
                DashboardView(model: model)
            } else if selectedTab == "History" {
                HistoryView(model: model)
            } else {
                Text("Select a view")
            }
        }
        .task {
            await model.loadLogs()
        }
        .toolbar {
            Button(action: {
                Task {
                    await model.loadLogs()
                }
            }) {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
        }
    }
}

struct DashboardView: View {
    @ObservedObject var model: LogModel
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Dashboard")
                    .font(.largeTitle)
                    .bold()
                
                HStack(spacing: 20) {
                    MetricCard(title: "Today", count: model.todayCount, icon: "calendar")
                    MetricCard(title: "Total", count: model.totalCount, icon: "tray.full.fill")
                }
                
                VStack(alignment: .leading) {
                    Text("Past 7 Days Activity")
                        .font(.headline)
                    Chart {
                        ForEach(model.lastSevenDaysActivity, id: \.0) { date, count in
                            BarMark(
                                x: .value("Date", date, unit: .day),
                                y: .value("Count", count)
                            )
                            .foregroundStyle(Color.accentColor.gradient)
                        }
                    }
                    .frame(height: 200)
                    .padding()
                    .background(Color(.windowBackgroundColor))
                    .cornerRadius(10)
                }
                
                VStack(alignment: .leading) {
                    Text("Destinations")
                        .font(.headline)
                        .padding(.bottom, 5)
                    
                    List(model.destinationTree, children: \.children) { node in
                        HStack {
                            Text(node.name)
                            Spacer()
                            Text("\(node.count)")
                                .foregroundColor(.secondary)
                                .font(.subheadline)
                                .monospacedDigit()
                            
                            Button(action: { model.showFolderInFinder(node: node) }) {
                                Image(systemName: "folder")
                            }
                            .buttonStyle(.plain)
                            .foregroundColor(.accentColor)
                            .help("Show in Finder")
                        }
                    }
                    .frame(minHeight: 400) // Give the tree some space
                    .background(Color(.windowBackgroundColor))
                    .cornerRadius(10)
                }
            }
            .padding()
        }
        .navigationTitle("Dashboard")
    }
}

struct HistoryView: View {
    @ObservedObject var model: LogModel
    
    var body: some View {
        VStack(alignment: .leading) {
            Text("Full History")
                .font(.largeTitle)
                .bold()
                .padding()
            
            Table(model.entries) {
                TableColumn("Time") { entry in
                    HStack {
                        Text(entry.timestamp, style: .date)
                        Text(entry.timestamp, style: .time)
                    }
                }
                TableColumn("File", value: \.fileName)
                TableColumn("Destination", value: \.category)
                TableColumn("Action") { entry in
                    Button("Show") {
                        model.showInFinder(path: entry.destinationPath)
                    }
                    .buttonStyle(.link)
                }
            }
            .contextMenu {
                Button("Refresh Logs") {
                    Task { await model.loadLogs() }
                }
            }
        }
        .navigationTitle("History")
    }
}

struct MetricCard: View {
    let title: String
    let count: Int
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundColor(.accentColor)
            VStack(alignment: .leading) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("\(count)")
                    .font(.title)
                    .bold()
            }
            Spacer()
        }
        .padding()
        .background(Color(.windowBackgroundColor))
        .cornerRadius(10)
        .frame(maxWidth: .infinity)
    }
}
