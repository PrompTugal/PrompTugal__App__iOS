import Foundation
import Testing
@testable import Team

// App Review readiness, team session: reminders (Q6, Q10), the planner store (Q10) and TeamStore's requests (Q8).
// Each rule has a control next to it: the same input that is allowed, so a test cannot pass by refusing everything.

private func tempDir(_ name: String) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name)-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func lisbon(_ day: String, _ clock: String) -> Date { Lisbon.instant(day: day, clock: clock)! }

private func event(_ slug: String, _ time: String, day: String = "2026-11-10", place: String = "Stage 2") -> Event {
    Event(date: day, time: time, title: slug.replacingOccurrences(of: "-", with: " "), place: place, kind: "session",
          official: true, page: "events/\(slug)/index.html")
}

// MARK: - Reminders (Q6, Q10)

@Suite("Reminder scheduler", .serialized)
@MainActor
struct ReminderSchedulerTests {
    private func defaults() -> UserDefaults {
        let suite = UserDefaults(suiteName: "reminders-\(UUID().uuidString)")!
        suite.set(true, forKey: "reminders.askedOnce")   // never show the system prompt in tests
        return suite
    }

    @Test func plansPicksAndStandupsWithSettings() async throws {
        let dir = try tempDir("rem")
        let now = lisbon("2026-11-10", "09:00")
        let schedule = ScheduleStore(directory: dir, clock: { now })
        schedule.updateEvents([event("keynote", "11:00-11:30"), event("panel", "15:00-15:40")])
        schedule.toggle("keynote"); schedule.toggle("panel")
        let team = TeamStore(directory: dir.appendingPathComponent("team"), fetch: { _ in throw URLError(.notConnectedToInternet) })
        let suite = defaults()
        let identity = TeamIdentityStore(defaults: suite)
        let reminders = ReminderScheduler(schedule: schedule, team: team, identity: identity, defaults: suite)
        #expect(reminders.leadMinutes == 10)

        await reminders.reschedule(now: now)
        #expect(reminders.planned.map(\.id) == ["pt.pick.keynote", "pt.pick.panel"])
        #expect(reminders.planned.first?.fire == lisbon("2026-11-10", "10:50"))

        reminders.leadMinutes = 30
        #expect(suite.integer(forKey: "reminders.leadMinutes") == 30)
        await reminders.reschedule(now: now)
        #expect(reminders.planned.first?.fire == lisbon("2026-11-10", "10:30"))

        reminders.picksOn = false
        await reminders.reschedule(now: now)
        #expect(reminders.planned.isEmpty)
    }

    @Test func aReminderOpensTheSessionInsideTheApp() throws {
        let pick = ReminderItem(id: "pt.pick.ai-doom-or-boom", kind: .pick, title: "x", body: "", fire: .now, start: .now,
                                url: URL(string: "https://promptugal.news/events/ai-doom-or-boom/index.html"),
                                scheme: "promptugal")
        #expect(pick.appLink.absoluteString == "promptugal://open/team.schedule?session=ai-doom-or-boom")
        let standup = ReminderItem(id: "pt.standup.2026-11-10-1200", kind: .standup, title: "x", body: "", fire: .now,
                                   start: .now, url: URL(string: "https://web-summit.sgit.ai/meetings/2026-11-10-1200/silvio/index.html"),
                                   scheme: "promptugal")
        let link = try #require(URLComponents(url: standup.appLink, resolvingAgainstBaseURL: false))
        #expect(link.scheme == "promptugal" && link.host == "open" && link.path == "/team.schedule")
        #expect(link.queryItems?.first?.value == "https://web-summit.sgit.ai/meetings/2026-11-10-1200/silvio/index.html")
    }

    @Test func aTappedReminderWaitsUntilTheAppTakesIt() {
        let url = URL(string: "promptugal://open/team.schedule?session=x")!
        // hold, not receive: receive also notifies the hosted app, whose own scheduler takes the link at once
        ReminderInbox.hold(url)
        #expect(ReminderInbox.take() == url)
        #expect(ReminderInbox.take() == nil)       // taken once
    }
}

// MARK: - Planner store (Q10)

@Suite("Planner store", .serialized)
@MainActor
struct PlannerStoreTests {
    nonisolated private static func centre(_ id: String, _ name: String, sessions: [String]) -> Data {
        let list = sessions.map { #"{"id":"s","title":"\#($0)","day":"2026-11-10","time":"14:00-14:30"}"# }
            .joined(separator: ",")
        return Data(#"{"person":{"id":"\#(id)","name":"\#(name)"},"event":{"sessions":[\#(list)]}}"#.utf8)
    }

    @Test func proposesAcceptsAndShowsTeammates() async throws {
        let dir = try tempDir("planner")
        let schedule = ScheduleStore(directory: dir, clock: { lisbon("2026-11-10", "08:00") })
        let fetch: TeamStore.Fetch = { url in
            if url.path.contains("people/vicky/") { return Self.centre("vicky", "Vicky Wang", sessions: ["panel two"]) }
            if url.path.contains("people/silvio/") { return Self.centre("silvio", "Silvio Switha", sessions: ["panel one"]) }
            throw URLError(.fileDoesNotExist)
        }
        let team = TeamStore(directory: dir.appendingPathComponent("team"), fetch: fetch)
        let suite = UserDefaults(suiteName: "planner-\(UUID().uuidString)")!
        let identity = TeamIdentityStore(defaults: suite)
        let planner = PlannerStore(schedule: schedule, team: team, identity: identity)
        let agenda = [event("panel-one", "14:00-14:30", place: "Stage 2"), event("panel-two", "14:00-14:30", place: "Stage 3"),
                      event("keynote", "10:00-10:30", place: "Centre Stage")]
        planner.updateAgenda(agenda)
        schedule.updateEvents(agenda)
        planner.day = "2026-11-10"

        let first = planner.plan
        #expect(!first.proposals.isEmpty)
        #expect(first.fixed.isEmpty)

        await team.refreshCentre(for: "vicky")
        await team.refreshCentre(for: "silvio")
        #expect(planner.teammates(for: "panel-two") == ["Vicky"])
        #expect(planner.teammates(for: "keynote").isEmpty)

        // accepting a proposal picks it, and the cached plan sees the change
        let keynote = try #require(planner.plan.proposals.first { $0.item.eventID == "keynote" })
        planner.accept([keynote])
        #expect(schedule.isPicked("keynote"))
        #expect(planner.plan.fixed.map(\.eventID) == ["keynote"])
        #expect(!planner.plan.proposals.contains { $0.item.eventID == "keynote" })
    }

    @Test func theDayStartsOnASummitDay() throws {
        let dir = try tempDir("planner-day")
        let planner = PlannerStore(schedule: ScheduleStore(directory: dir),
                                   team: TeamStore(directory: dir.appendingPathComponent("t"), fetch: { _ in Data() }),
                                   identity: TeamIdentityStore(defaults: UserDefaults(suiteName: UUID().uuidString)!))
        #expect(PlannerStore.summitDays.contains(planner.day))
        #expect(planner.days == PlannerStore.summitDays)      // no agenda yet
    }
}

// MARK: - TeamStore through HTTPClient (Q8)

@Suite("Team requests")
struct TeamRequestTests {
    @Test func everyTeamRequestHasALabelForDebugNetwork() {
        let base = TeamEndpoints.base
        #expect(TeamStore.label(for: base.appendingPathComponent("me.json")) == "team.me")
        #expect(TeamStore.label(for: base.appendingPathComponent("meetings/index.md")) == "team.meetings")
        #expect(TeamStore.label(for: base.appendingPathComponent("people/silvio/app/data.json")) == "team.data.silvio")
        #expect(TeamStore.label(for: base.appendingPathComponent("wakes/index.md")) == "team.wakes")
    }

    @Test func lisbonDayIsOneHelper() {
        #expect(Lisbon.day(lisbon("2026-11-10", "23:59")) == "2026-11-10")
        #expect(Lisbon.day(lisbon("2026-11-11", "00:00")) == "2026-11-11")
        // control: a UTC day boundary in summer, when Lisbon is UTC+1
        #expect(Lisbon.day(ScheduleTime.parse("2026-07-01T23:30:00Z")!) == "2026-07-02")
    }
}
