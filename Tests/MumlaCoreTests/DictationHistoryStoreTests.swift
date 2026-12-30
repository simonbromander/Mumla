import Foundation
import XCTest
@testable import MumlaCore

final class DictationHistoryStoreTests: XCTestCase {
    func testAppendKeepsNewestRecordsWithinLimit() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MumlaHistoryStoreTests-\(UUID().uuidString)", isDirectory: true)
        let store = DictationHistoryStore(directory: directory, limit: 2)

        try store.append(DictationRecord(text: "first", language: .swedish))
        try store.append(DictationRecord(text: "second", language: .english))
        let records = try store.append(DictationRecord(text: "third", language: .swedish))

        XCTAssertEqual(records.map(\.text), ["third", "second"])
        XCTAssertEqual(try store.load().map(\.text), ["third", "second"])

        try? FileManager.default.removeItem(at: directory)
    }

    func testDeletedDictionaryEntryReturnsToItsPlace() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MumlaDictionaryUndoTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = DictionaryStore(directory: directory)
        for word in ["three", "two", "one"] { try store.add(original: word, replacement: word.uppercased()) }
        let entries = try store.load()

        for entry in entries {
            let removed = RemovedDictionaryEntry(entry, in: entries)
            XCTAssertEqual(try store.delete(id: entry.id).count, 2)
            XCTAssertEqual(try store.restore(removed), entries)
            XCTAssertEqual(try store.load(), entries)
            XCTAssertEqual(try store.restore(removed), entries, "A second undo changes nothing")
        }

        let removed = RemovedDictionaryEntry(entries[1], in: entries)
        try store.delete(id: entries[1].id)
        let newer = try store.add(original: "Two", replacement: "Newer")
        XCTAssertEqual(try store.restore(removed), newer)
    }

    func testDictionaryStoreAddsReplacesAndDeletesEntries() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MumlaDictionaryStoreTests-\(UUID().uuidString)", isDirectory: true)
        let store = DictionaryStore(directory: directory)

        var entries = try store.add(original: "Kubernetis", replacement: "Kubernetes")
        XCTAssertEqual(entries.map(\.replacement), ["Kubernetes"])

        entries = try store.add(original: "kubernetis", replacement: "Kubernetes")
        XCTAssertEqual(entries.count, 1)

        entries = try store.delete(id: entries[0].id)
        XCTAssertTrue(entries.isEmpty)
        XCTAssertTrue(try store.load().isEmpty)

        try? FileManager.default.removeItem(at: directory)
    }
}
