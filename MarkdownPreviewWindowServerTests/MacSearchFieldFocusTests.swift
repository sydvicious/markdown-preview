//
// Copyright ©2026 Syd Polk. All Rights Reserved.
// SPDX-License-Identifier: BSD-3-Clause
//

import AppKit
import Testing
@testable import MarkdownPreview

#if os(macOS)
/// Moving keyboard focus into a search field through AppKit.
///
/// SwiftUI's `@FocusState` cannot reach the "Search in file" field while it is
/// hosted in the title bar, so Find put focus nowhere. `MacSearchFieldFocus`
/// finds the field by its placeholder, wherever the window keeps it, and makes
/// it first responder.
@MainActor
struct MacSearchFieldFocusTests {

    /// Hands the toolbar the one item whose view the test supplies.
    private final class ToolbarDelegate: NSObject, NSToolbarDelegate {
        static let itemIdentifier = NSToolbarItem.Identifier("SearchItem")
        let itemView: NSView

        init(itemView: NSView) {
            self.itemView = itemView
        }

        func toolbar(
            _ toolbar: NSToolbar,
            itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
            willBeInsertedIntoToolbar flag: Bool
        ) -> NSToolbarItem? {
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.view = itemView
            return item
        }

        func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
            [Self.itemIdentifier]
        }

        func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
            [Self.itemIdentifier]
        }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        return window
    }

    private func makeSearchField(placeholder: String) -> NSTextField {
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 180, height: 22))
        field.placeholderString = placeholder
        return field
    }

    /// The text field that holds keyboard focus: either the first responder
    /// itself, or the field that owns the field editor that does.
    private func focusedTextField(in window: NSWindow) -> NSTextField? {
        if let fieldEditor = window.firstResponder as? NSTextView {
            return fieldEditor.delegate as? NSTextField
        }
        return window.firstResponder as? NSTextField
    }

    /// Puts `field` in a toolbar item of `window`, where the app's detail
    /// field is when the window is wide. Returns the toolbar's delegate, which
    /// the toolbar does not retain; the caller keeps it alive.
    private func putInToolbar(_ field: NSTextField, of window: NSWindow) -> ToolbarDelegate {
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 28))
        container.addSubview(field)
        let delegate = ToolbarDelegate(itemView: container)
        let toolbar = NSToolbar(identifier: "MacSearchFieldFocusTests")
        toolbar.delegate = delegate
        window.toolbar = toolbar
        return delegate
    }

    @Test func focusesTheDetailFieldHostedInTheToolbar() {
        let window = makeWindow()
        defer { window.close() }
        let detailField = makeSearchField(placeholder: ContentView.detailSearchFieldPlaceholder)
        let delegate = putInToolbar(detailField, of: window)

        let focused = MacSearchFieldFocus.focus(.detail, in: window)

        #expect(focused)
        #expect(focusedTextField(in: window) === detailField)
        withExtendedLifetime(delegate) {}
    }

    @Test func focusesTheDetailFieldInTheContentView() {
        let window = makeWindow()
        defer { window.close() }
        let detailField = makeSearchField(placeholder: ContentView.detailSearchFieldPlaceholder)
        let pane = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 600))
        pane.addSubview(detailField)
        window.contentView?.addSubview(pane)

        let focused = MacSearchFieldFocus.focus(.detail, in: window)

        #expect(focused)
        #expect(focusedTextField(in: window) === detailField)
    }

    @Test func focusesTheListFieldAndNotTheDetailField() {
        let window = makeWindow()
        defer { window.close() }
        let listField = makeSearchField(placeholder: ContentView.listSearchFieldPlaceholder)
        let detailField = makeSearchField(placeholder: ContentView.detailSearchFieldPlaceholder)
        window.contentView?.addSubview(detailField)
        window.contentView?.addSubview(listField)

        let focused = MacSearchFieldFocus.focus(.list, in: window)

        #expect(focused)
        #expect(focusedTextField(in: window) === listField)
    }

    @Test func leavesFocusAloneWhenTheWindowHasNoSuchField() {
        let window = makeWindow()
        defer { window.close() }
        let otherField = makeSearchField(placeholder: "Something else")
        window.contentView?.addSubview(otherField)
        let responderBefore = window.firstResponder

        let focused = MacSearchFieldFocus.focus(.detail, in: window)

        #expect(!focused)
        #expect(window.firstResponder === responderBefore)
    }

    // MARK: - Tab: from one search field to the other

    @Test func movesFocusFromTheDetailFieldInTheToolbarToTheListField() {
        let window = makeWindow()
        defer { window.close() }
        let listField = makeSearchField(placeholder: ContentView.listSearchFieldPlaceholder)
        window.contentView?.addSubview(listField)
        let detailField = makeSearchField(placeholder: ContentView.detailSearchFieldPlaceholder)
        let delegate = putInToolbar(detailField, of: window)
        window.makeFirstResponder(detailField)

        let moved = MacSearchFieldFocus.focusOtherField(from: window.firstResponder, in: window)

        #expect(moved)
        #expect(focusedTextField(in: window) === listField)
        withExtendedLifetime(delegate) {}
    }

    @Test func movesFocusFromTheListFieldToTheDetailFieldInTheToolbar() {
        let window = makeWindow()
        defer { window.close() }
        let listField = makeSearchField(placeholder: ContentView.listSearchFieldPlaceholder)
        window.contentView?.addSubview(listField)
        let detailField = makeSearchField(placeholder: ContentView.detailSearchFieldPlaceholder)
        let delegate = putInToolbar(detailField, of: window)
        window.makeFirstResponder(listField)

        let moved = MacSearchFieldFocus.focusOtherField(from: window.firstResponder, in: window)

        #expect(moved)
        #expect(focusedTextField(in: window) === detailField)
        withExtendedLifetime(delegate) {}
    }

    @Test func movesNothingWhenNeitherSearchFieldHasFocus() {
        let window = makeWindow()
        defer { window.close() }
        let listField = makeSearchField(placeholder: ContentView.listSearchFieldPlaceholder)
        let detailField = makeSearchField(placeholder: ContentView.detailSearchFieldPlaceholder)
        let otherField = makeSearchField(placeholder: "Something else")
        window.contentView?.addSubview(listField)
        window.contentView?.addSubview(detailField)
        window.contentView?.addSubview(otherField)
        window.makeFirstResponder(otherField)

        let moved = MacSearchFieldFocus.focusOtherField(from: window.firstResponder, in: window)

        #expect(!moved)
        #expect(focusedTextField(in: window) === otherField)
    }

    /// With no document open there is no detail field, and the list field
    /// keeps focus.
    @Test func leavesTheListFieldFocusedWhenThereIsNoDetailField() {
        let window = makeWindow()
        defer { window.close() }
        let listField = makeSearchField(placeholder: ContentView.listSearchFieldPlaceholder)
        window.contentView?.addSubview(listField)
        window.makeFirstResponder(listField)

        let moved = MacSearchFieldFocus.focusOtherField(from: window.firstResponder, in: window)

        #expect(!moved)
        #expect(focusedTextField(in: window) === listField)
    }
}
#endif
