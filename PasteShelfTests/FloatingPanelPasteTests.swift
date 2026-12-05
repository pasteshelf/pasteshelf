//
//  FloatingPanelPasteTests.swift
//  PasteShelfTests
//
//  Regression tests for copying items back to the pasteboard from the
//  floating panel. URL items used to be written as an NSURL object only,
//  which leaves no plain-text representation on the pasteboard and makes
//  "https://…" items impossible to paste into text fields.
//

import AppKit
import Foundation
import Testing
@testable import PasteShelf

@MainActor
struct FloatingPanelPasteTests {
    private func makeViewModel() -> (FloatingPanelViewModel, StorageManager) {
        let storage = StorageManager.forTesting()
        return (FloatingPanelViewModel(storageManager: storage), storage)
    }

    private func makePasteboard() -> NSPasteboard {
        NSPasteboard(name: NSPasteboard.Name("PasteShelfTests-\(UUID().uuidString)"))
    }

    private func storeURLItem(
        _ urlString: String,
        plainText: String?,
        in storage: StorageManager
    ) async -> ClipboardItem? {
        let content = ClipboardContent(
            primaryType: .url,
            availableTypes: [.url, .plainText],
            plainText: plainText,
            url: URL(string: urlString),
            contentHash: UUID().uuidString
        )
        _ = await storage.save(content: content, from: nil)
        return await storage.fetchItem(byId: content.id)
    }

    @Test("HTTPS URL items are written as plain text so they can be pasted")
    func urlItemWritesPlainText() async throws {
        let (viewModel, storage) = makeViewModel()
        let urlString = "https://example.com/path?q=1"

        let storedItem = await storeURLItem(urlString, plainText: urlString, in: storage)
        let item = try #require(storedItem)
        let contentData = try #require(item.content)

        let pasteboard = makePasteboard()
        defer { pasteboard.releaseGlobally() }

        let wrote = viewModel.writeContent(of: contentData, contentType: .url, to: pasteboard)

        #expect(wrote)
        #expect(pasteboard.string(forType: .string) == urlString)
        #expect(pasteboard.string(forType: .URL) == urlString)
    }

    @Test("URL items without stored plain text still copy the URL string")
    func urlItemWithoutPlainTextFallsBackToURLString() async throws {
        let (viewModel, storage) = makeViewModel()
        let urlString = "https://example.com/no-plain-text"

        let storedItem = await storeURLItem(urlString, plainText: nil, in: storage)
        let item = try #require(storedItem)
        let contentData = try #require(item.content)

        let pasteboard = makePasteboard()
        defer { pasteboard.releaseGlobally() }

        let wrote = viewModel.writeContent(of: contentData, contentType: .url, to: pasteboard)

        #expect(wrote)
        #expect(pasteboard.string(forType: .string) == urlString)
    }

    @Test("URL items keep non-ASCII characters when pasted as text")
    func urlItemPreservesNonASCIICharacters() async throws {
        let (viewModel, storage) = makeViewModel()
        let urlString = "https://例子.测试/路径?q=值"

        let storedItem = await storeURLItem(urlString, plainText: urlString, in: storage)
        let item = try #require(storedItem)
        let contentData = try #require(item.content)

        let pasteboard = makePasteboard()
        defer { pasteboard.releaseGlobally() }

        let wrote = viewModel.writeContent(of: contentData, contentType: .url, to: pasteboard)

        #expect(wrote)
        #expect(pasteboard.string(forType: .string) == urlString)
    }

    @Test("Copying an empty item reports failure instead of a silent success")
    func emptyContentReportsFailure() async throws {
        let (viewModel, storage) = makeViewModel()

        let content = ClipboardContent(
            primaryType: .plainText,
            availableTypes: [.plainText],
            contentHash: UUID().uuidString
        )
        _ = await storage.save(content: content, from: nil)

        let storedItem = await storage.fetchItem(byId: content.id)
        let item = try #require(storedItem)
        let contentData = try #require(item.content)

        let pasteboard = makePasteboard()
        defer { pasteboard.releaseGlobally() }

        let wrote = viewModel.writeContent(of: contentData, contentType: .plainText, to: pasteboard)

        #expect(!wrote)
    }
}
