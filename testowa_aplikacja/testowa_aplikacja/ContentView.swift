import SwiftUI
import UserNotifications

// MODEL
struct Task: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var notes: String?
    var date: Date?
    var notify: Bool = false
    var emoji: String = "📝"
}

// STORE
final class TaskStore: ObservableObject {
    @Published var tasks: [Task] = [] { didSet { save() } }
    private let key = "MultiplatformTaskPlanner.tasks"

    init() { load() }

    func add(_ task: Task) {
        tasks.append(task)
        if task.notify, let date = task.date {
            NotificationManager.shared.scheduleNotification(for: task, at: date)
        }
    }

    func remove(at offsets: IndexSet) {
        for idx in offsets {
            NotificationManager.shared.removeNotification(for: tasks[idx])
        }
        tasks.remove(atOffsets: offsets)
    }

    func update(_ task: Task) {
        if let i = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[i] = task
            NotificationManager.shared.removeNotification(for: task)
            if task.notify, let date = task.date {
                NotificationManager.shared.scheduleNotification(for: task, at: date)
            }
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tasks) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([Task].self, from: data) {
            tasks = decoded
        }
    }
}

// NOTIFICATIONS
final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}
    
    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _,_ in }
    }

    func scheduleNotification(for task: Task, at date: Date) {
        guard task.notify else { return }
        let content = UNMutableNotificationContent()
        content.title = task.title
        if let notes = task.notes { content.body = notes }
        content.sound = .default
        
        let comps = Calendar.current.dateComponents([.year,.month,.day,.hour,.minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: task.id.uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    func removeNotification(for task: Task) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [task.id.uuidString])
    }
}

// GŁÓWNY WIDOK
struct ContentView: View {
    @StateObject private var store = TaskStore()
    @State private var showAdd = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [.blue.opacity(0.2), .purple.opacity(0.2)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            NavigationView {
                List {
                    ForEach(store.tasks) { task in
                        TaskRow(task: task) { store.update($0) }
                    }
                    .onDelete(perform: store.remove)
                }
                .scrollContentBackground(.hidden)
                .navigationTitle("📅 Task Planner")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button { showAdd = true } label: {
                            Label("Dodaj", systemImage: "plus.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .blue)
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddTaskView { store.add($0); showAdd = false }
        }
        .onAppear { NotificationManager.shared.requestAuthorization() }
    }
}

// POJEDYNCZE ZADANIE
struct TaskRow: View {
    var task: Task
    var onUpdate: (Task) -> Void

    var body: some View {
        HStack {
            Text(task.emoji).font(.largeTitle)
            VStack(alignment: .leading) {
                Text(task.title).font(.headline)
                if let notes = task.notes { Text(notes).font(.subheadline).foregroundStyle(.secondary) }
                if task.notify, let date = task.date {
                    Text("🔔 \(date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// DODAWANIE ZADANIA
struct AddTaskView: View {
    @Environment(\.presentationMode) var presentation
    @State private var title = ""
    @State private var notes = ""
    @State private var emoji = "📝"
    @State private var notify = false
    @State private var date = Date()

    var onAdd: (Task) -> Void

    var body: some View {
        NavigationView {
            Form {
                TextField("Emoji", text: $emoji).font(.largeTitle)
                TextField("Tytuł", text: $title)
                TextField("Notatki", text: $notes)
                Toggle("Powiadomienie", isOn: $notify)
                if notify { DatePicker("Data", selection: $date) }
            }
            .navigationTitle("Nowe zadanie")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { presentation.wrappedValue.dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Dodaj") {
                        onAdd(Task(title: title, notes: notes.isEmpty ? nil : notes,
                                   date: notify ? date : nil, notify: notify, emoji: emoji))
                    }
                }
            }
        }
    }
}

// APP ENTRY
@main
struct MultiplatformTaskPlannerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
