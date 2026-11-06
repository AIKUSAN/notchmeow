import Foundation

/// The service pills' sums, pure (upstream #860, #862, #861). The Windows twins are `stripe_balance`, `github_pages` and `repo_stars` in
/// `windows/src-tauri/src/integrations.rs`; n8n's rule is that file's `is_new`.
enum ServiceTotals {
    /// Stripe: the available and pending buckets in the first bucket's currency, added up, so 100 EUR and 100 USD never read as 200 EUR. Nil when no bucket names a currency.
    static func stripeBalance(_ json: [String: Any]) -> (amount: Int, currency: String)? {
        let buckets = (json["available"] as? [[String: Any]] ?? []) + (json["pending"] as? [[String: Any]] ?? [])
        guard let currency = buckets.first?["currency"] as? String else { return nil }
        let amount = buckets.filter { ($0["currency"] as? String) == currency }.compactMap { $0["amount"] as? Int }.reduce(0, +)
        return (amount, currency)
    }

    static let githubPageSize = 100
    /// 5,000 repositories at most: with the stats read every 5 minutes, at most 600 requests an hour of GitHub's 5,000.
    static let githubMaxPages = 50

    /// How many pages of `githubPageSize` the owned repositories fill, between 1 and `githubMaxPages`.
    static func githubPages(totalRepos: Int) -> Int { max(1, min(githubMaxPages, (totalRepos + githubPageSize - 1) / githubPageSize)) }

    /// The stars of one page of repositories; a repository with no count adds nothing.
    static func repoStars(_ repos: [[String: Any]]) -> Int { repos.reduce(0) { $0 + (($1["stargazers_count"] as? Int) ?? 0) } }

    /// The page to read after `page`: only when it came back full and the count says there are more. Nil ends the count.
    static func githubNextPage(after page: Int, pageCount: Int, totalRepos: Int) -> Int? {
        pageCount >= githubPageSize && page < githubPages(totalRepos: totalRepos) ? page + 1 : nil
    }

    /// n8n: whether a finished execution is announced (sound, badge). The first one seen after launch is only remembered, so a run from before launch is never
    /// replayed; the Windows twin's `is_new` does the same.
    static func n8nAnnounces(previous: String?, id: String) -> Bool { previous.map { $0 != id } ?? false }
}
