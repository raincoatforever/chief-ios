import Foundation

enum SeedData {
    static let lena = Person(name: "Lena Cho", email: "lena@boardroom.com", initials: "LC", avatarHex: 0x436B62)
    static let marcus = Person(name: "Marcus Rivera", email: "marcus@boardroom.com", initials: "MR", avatarHex: 0x7A5B3A)
    static let priya = Person(name: "Priya Shah", email: "priya@example.com", initials: "PS", avatarHex: 0x7A5B3A)
    static let tom = Person(name: "Tom Beale", email: "tom@example.com", initials: "TB", avatarHex: 0x436B62)
    static let devon = Person(name: "Devon Lee", email: "devon@designstudio.com", initials: "DV", avatarHex: 0x3A4A7A)
    static let landlord = Person(name: "Ray Halligan", email: "ray@halligan.realty", initials: "LL", avatarHex: 0x8A4A3A)
    static let sam = Person(name: "Sam Northwind", email: "sam@northwind.co", initials: "SN", avatarHex: 0x3A4A7A)

    static let messages: [Message] = [
        Message(from: lena, subject: "Re: board prep — moving Thu",
                preview: "Need to push our board call to Thursday 2pm, hope that works.",
                body: "Hi all — Marcus has a conflict at 11 so I’d like to push to Thursday 2pm. Let me know if that works your end. — Lena",
                sentAt: Date().addingTimeInterval(-3 * 3600)),
        Message(from: marcus, subject: "Re: board prep — moving Thu",
                preview: "Thursday at 2 works for me — yourself?",
                body: "Thursday 2 works on my side. Maya, what does your calendar say? — Marcus",
                sentAt: Date().addingTimeInterval(-2 * 3600)),
        Message(from: priya, subject: "Re: board prep — moving Thu",
                preview: "Same — what time are we landing on?",
                body: "Happy with whatever — would love to know the final time so I can move my afternoon. — Priya",
                sentAt: Date().addingTimeInterval(-1 * 3600))
    ]

    static let boardObligation = Obligation(
        id: UUID(),
        title: "Decide the Thursday board slot",
        summary: "3 threads + a calendar clash, rolled into one call.",
        context: "Lena moved the board call to Thu 2:00 — that collides with your investor 1:1. Marcus and Priya have both replied asking what works for you.",
        stakes: .high,
        state: .needsYou,
        recommendation: "Keep the investor 1:1 and offer the board Fri 10:00 — the only slot all five are free.",
        draft: Draft(
            to: [lena, marcus, priya],
            subject: "Re: board prep — moving Thu",
            body: "Thursday 2 won’t work my end, apologies. Friday at 10 is open for everyone — I’ll send the invite unless I hear otherwise. — M"
        ),
        participants: [lena, marcus, priya],
        messages: messages,
        createdAt: Date()
    )

    static let devonObligation = Obligation(
        id: UUID(),
        title: "Devon — designer intro",
        summary: "Warm, two lines, CC’d",
        context: "Sam asked for a designer intro 3 days ago. Devon is your top pick.",
        stakes: .medium,
        state: .drafted,
        recommendation: nil,
        draft: Draft(
            to: [sam, devon],
            subject: "Intro: Devon ↔ Sam",
            body: "Hi Sam — meet Devon Lee, the designer I mentioned. Devon, Sam runs product at Northwind and is exactly the kind of work you love. I’ll let you two take it from here. — M"
        ),
        participants: [sam, devon],
        messages: [],
        createdAt: Date().addingTimeInterval(-3 * 86400)
    )

    static let landlordObligation = Obligation(
        id: UUID(),
        title: "Landlord — lease renewal",
        summary: "Declines the raise, counters",
        context: "Renewal terms came in with a 9% bump. Market suggests ~4%.",
        stakes: .medium,
        state: .drafted,
        recommendation: nil,
        draft: Draft(
            to: [landlord],
            subject: "Re: Lease renewal — 1422 Lake",
            body: "Hi Ray — thanks for the renewal terms. I’m happy to re-sign, but the 9% bump is steeper than the market here; I’d like to land at 4%. If that works I can sign this week. — Maya"
        ),
        participants: [landlord],
        messages: [],
        createdAt: Date().addingTimeInterval(-86400)
    )

    static let handledItems: [HandledItem] = [
        HandledItem(icon: "checkmark", text: "Filed 2 receipts to “Expenses”"),
        HandledItem(icon: "checkmark", text: "Archived 2 newsletters you never open"),
        HandledItem(icon: "checkmark", text: "Confirmed Tuesday’s dentist slot"),
        HandledItem(icon: "checkmark", text: "Blocked 1 spammer"),
        HandledItem(icon: "checkmark", text: "Filed receipt from Lyft to “Travel”"),
        HandledItem(icon: "checkmark", text: "Summarized the Pulse weekly digest"),
    ]

    static let ledger: [LedgerEntry] = [
        LedgerEntry(id: UUID(), direction: .owedToYou, person: priya,
                    title: "Priya — the Q3 numbers",
                    detail: "You asked 6 days ago · no reply",
                    isWarning: true, hasDraft: false, actionLabel: "Chase",
                    dueDate: nil, openedAt: Date().addingTimeInterval(-6 * 86400)),
        LedgerEntry(id: UUID(), direction: .owedToYou, person: tom,
                    title: "Tom — countersigned contract",
                    detail: "Promised “by Wed” · 2 days ago",
                    isWarning: false, hasDraft: false, actionLabel: "Chase",
                    dueDate: nil, openedAt: Date().addingTimeInterval(-2 * 86400)),
        LedgerEntry(id: UUID(), direction: .youOwe, person: devon,
                    title: "Devon — designer intro",
                    detail: "Asked 3 days ago · draft ready",
                    isWarning: false, hasDraft: true, actionLabel: "Send",
                    dueDate: nil, openedAt: Date().addingTimeInterval(-3 * 86400)),
        LedgerEntry(id: UUID(), direction: .youOwe, person: landlord,
                    title: "Landlord — lease decision",
                    detail: "Due Monday",
                    isWarning: true, hasDraft: false, actionLabel: "Draft",
                    dueDate: Date().addingTimeInterval(3 * 86400), openedAt: Date().addingTimeInterval(-86400)),
    ]

    static let modelAssignments: [ModelAssignment] = [
        ModelAssignment(job: "Sorting & reading", model: "GPT-5.4 nano"),
        ModelAssignment(job: "Voice → text", model: "gpt-4o-transcribe"),
        ModelAssignment(job: "Drafting & polish", model: "GPT-5.4 mini"),
        ModelAssignment(job: "Hard calls", model: "GPT-5.5"),
    ]
}
