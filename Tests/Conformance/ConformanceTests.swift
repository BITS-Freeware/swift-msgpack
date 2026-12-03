import Foundation
import Testing
@testable import MessagePack

/// Runs the full vendored msgpack-test-suite and reconciles the results with
/// `expected-failures.txt`.
///
/// The list may only shrink: a case that is listed but now passes is an error
/// (the list must be updated), and a case that is not listed but fails is an
/// error (a real bug).
@Suite("Conformance")
struct ConformanceTests {
    /// Locate the vendored suite directory inside the test bundle.
    private static func suiteDirectory() throws -> URL {
        // The suite is vendored at Tests/Conformance/msgpack-test-suite/ and
        // copied into the test bundle as a resource.
        guard let dir = Bundle.module.url(forResource: "msgpack-test-suite", withExtension: nil) else {
            throw ConformanceError.badFormat
        }
        guard FileManager.default.fileExists(atPath: dir.appendingPathComponent("msgpack-test-suite.json").path) else {
            throw ConformanceError.badFormat
        }
        return dir
    }

    private static func loadExpectedFailures() throws -> [String: String] {
        let url = try suiteDirectory().appendingPathComponent("expected-failures.txt")
        let data = try Data(contentsOf: url)
        let text = String(data: data, encoding: .utf8) ?? ""
        var map: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            // Format: <id> <reason>
            let parts = trimmed.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            let id = String(parts[0])
            let reason = parts.count > 1 ? String(parts[1]) : ""
            map[id] = reason
        }
        return map
    }

    @Test("every case matches its expected status")
    func conformance() throws {
        let dir = try Self.suiteDirectory()
        let cases = try ConformanceSuite.load(from: dir)
        let expected = try Self.loadExpectedFailures()
        let results = ConformanceHarness.run(cases: cases)

        var problems: [String] = []

        for r in results {
            let listed = expected[r.id] != nil
            if r.passed && listed {
                problems.append("\(r.id): listed as expected-failure but now PASSES — remove it from expected-failures.txt")
            }
            if !r.passed && !listed {
                problems.append("\(r.id): UNEXPECTED FAILURE: \(r.failures.joined(separator: "; "))")
            }
        }

        // Also: every listed id must actually exist in the suite.
        for id in expected.keys {
            if !results.contains(where: { $0.id == id }) {
                problems.append("\(id): listed in expected-failures.txt but not present in the suite")
            }
        }

        let passed = results.filter(\.passed).count
        let failed = results.count - passed
        let listedCount = expected.count

        if !problems.isEmpty {
            // Print a summary for the log, then fail.
            var summary = "conformance: \(passed)/\(results.count) passed, \(failed) failed, \(listedCount) listed\n"
            summary += problems.joined(separator: "\n")
            print(summary)
            #expect(false, Comment(stringLiteral: summary))
        } else {
            // All good. Emit a one-line summary to the log.
            print("conformance: \(passed)/\(results.count) passed, \(listedCount) expected-failures")
        }
    }
}
