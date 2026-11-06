import Foundation

// The service pills' sums (ServiceTotals.swift). Run through scripts/test-service-totals.sh; nothing here reaches the network.

@main
enum ServiceTotalsTests {
    typealias S = ServiceTotals

    @MainActor static func main() {
        CT.section("Stripe: one currency, the first bucket's (upstream #860)")
        let mixed: [String: Any] = [
            "available": [["amount": 10000, "currency": "eur"], ["amount": 5000, "currency": "usd"]] as [[String: Any]],
            "pending": [["amount": 2000, "currency": "eur"], ["amount": 3000, "currency": "usd"]] as [[String: Any]],
        ]
        CT.check("the euros only", S.stripeBalance(mixed)?.amount, 12000)
        CT.check("labelled in euros", S.stripeBalance(mixed)?.currency, "eur")
        let one: [String: Any] = [
            "available": [["amount": 700, "currency": "usd"]] as [[String: Any]],
            "pending": [["amount": 300, "currency": "usd"]] as [[String: Any]],
        ]
        CT.check("one currency: available and pending add up", S.stripeBalance(one)?.amount, 1000)
        let pendingOnly: [String: Any] = ["available": [] as [[String: Any]], "pending": [["amount": 50, "currency": "gbp"]] as [[String: Any]]]
        CT.check("pending only", S.stripeBalance(pendingOnly)?.currency, "gbp")
        CT.checkTrue("no bucket: nothing", S.stripeBalance([:]) == nil)
        CT.checkTrue("a bucket with no currency: nothing", S.stripeBalance(["available": [["amount": 5]] as [[String: Any]]]) == nil)

        CT.section("GitHub: stars past the first 100 repositories (upstream #862)")
        CT.check("the page size", S.githubPageSize, 100)
        CT.check("the cap", S.githubMaxPages, 50)
        CT.check("no repositories: one page", S.githubPages(totalRepos: 0), 1)
        CT.check("a count below zero: one page", S.githubPages(totalRepos: -3), 1)
        CT.check("100: one page", S.githubPages(totalRepos: 100), 1)
        CT.check("101: two pages", S.githubPages(totalRepos: 101), 2)
        CT.check("250: three pages", S.githubPages(totalRepos: 250), 3)
        CT.check("5,000: fifty pages", S.githubPages(totalRepos: 5000), 50)
        CT.check("9,999: still fifty", S.githubPages(totalRepos: 9999), 50)
        CT.check("stars add up; a repository with no count adds nothing",
                 S.repoStars([["stargazers_count": 42], ["stargazers_count": 10], ["name": "x"], ["stargazers_count": 0]]), 52)
        CT.check("a full first page of 250 goes on", S.githubNextPage(after: 1, pageCount: 100, totalRepos: 250), 2)
        CT.check("and the second", S.githubNextPage(after: 2, pageCount: 100, totalRepos: 250), 3)
        CT.check("the last page ends it", S.githubNextPage(after: 3, pageCount: 100, totalRepos: 250), nil)
        CT.check("a short page ends it", S.githubNextPage(after: 1, pageCount: 40, totalRepos: 250), nil)
        CT.check("a count of 100 reads one page", S.githubNextPage(after: 1, pageCount: 100, totalRepos: 100), nil)
        CT.check("never past fifty pages", S.githubNextPage(after: 50, pageCount: 100, totalRepos: 9999), nil)

        CT.section("n8n: a run from before launch is never replayed (upstream #861; Windows' is_new)")
        CT.checkTrue("the first finished run seen is only remembered", !S.n8nAnnounces(previous: nil, id: "41"))
        CT.checkTrue("the same run again: nothing", !S.n8nAnnounces(previous: "41", id: "41"))
        CT.checkTrue("a new run is announced", S.n8nAnnounces(previous: "41", id: "42"))
        CT.finish()
    }
}
