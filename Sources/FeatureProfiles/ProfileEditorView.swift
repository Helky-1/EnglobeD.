#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI

/// The edits collected by `ProfileEditorView`, handed back to the app so it
/// can create or update a profile.
///
/// Account selection and Plex Home-user mapping no longer live in the editor
/// — they moved out to Settings → Servers & Libraries → per-server details.
/// The fields are still on the draft so callers can preserve them across an
/// update (e.g. Settings carries the existing values through unchanged).
public struct ProfileDraft: Equatable, Sendable {
    /// `nil` when creating a new profile; the existing id when editing.
    public var id: String?
    public var name: String
    public var avatarSymbol: String
    public var colorIndex: Int
    /// Optional account this profile is *backed by* (Plex or legacy media server). Kept
    /// on the draft for callers that want to preserve it; not editable here.
    public var linkedAccountID: String?
    /// The account subset this profile uses. Kept on the draft for callers
    /// that want to preserve it; not editable here. Settings → Servers &
    /// Libraries is the new authoritative surface for this.
    public var activeAccountIDs: [String]
    /// Plex Home user fields. Kept on the draft for callers that want to
    /// preserve them; not editable here. Settings → Servers & Libraries →
    /// Plex server is the new authoritative surface.
    public var plexHomeUserID: String?
    public var plexHomeUserName: String?
    public var plexHomeUserAccountID: String?
    public var plexHomeUserRequiresPIN: Bool?
    public var plexHomeUserAvatarURL: String?
    /// Per–Plex-account Home-user mappings (see `Profile.plexHomeUserBindings`).
    public var plexHomeUserBindings: [String: PlexHomeUserBinding]?
    /// Optional opt-in profile photo URL (see `Profile.avatarImageURL`).
    /// When non-nil the avatar renders this image; nil falls back to the
    /// symbol + color combination.
    public var avatarImageURL: String?
    public var avatarPhotoSource: ProfilePhotoSource?
    /// Optional emoji avatar (see `Profile.avatarEmoji`). When non-nil the
    /// avatar renders this emoji on the colored tile; wins over the symbol but
    /// loses to a photo.
    public var avatarEmoji: String?
    /// Optional background colour for an emoji avatar (see
    /// `Profile.avatarEmojiColorIndex`). `nil` = neutral disc (default).
    public var avatarEmojiColorIndex: Int?
    /// Whether the viewer changed the avatar kind or photo in this editor. A
    /// name or colour edit leaves a photo restored while editing untouched.
    public var avatarPhotoChanged: Bool

    public init(
        id: String?,
        name: String,
        avatarSymbol: String,
        colorIndex: Int,
        linkedAccountID: String? = nil,
        activeAccountIDs: [String] = [],
        plexHomeUserID: String? = nil,
        plexHomeUserName: String? = nil,
        plexHomeUserAccountID: String? = nil,
        plexHomeUserRequiresPIN: Bool? = nil,
        plexHomeUserAvatarURL: String? = nil,
        plexHomeUserBindings: [String: PlexHomeUserBinding]? = nil,
        avatarImageURL: String? = nil,
        avatarPhotoSource: ProfilePhotoSource? = nil,
        avatarEmoji: String? = nil,
        avatarEmojiColorIndex: Int? = nil,
        avatarPhotoChanged: Bool = true
    ) {
        self.id = id
        self.name = name
        self.avatarSymbol = avatarSymbol
        self.colorIndex = colorIndex
        self.linkedAccountID = linkedAccountID
        self.activeAccountIDs = activeAccountIDs
        self.plexHomeUserID = plexHomeUserID
        self.plexHomeUserName = plexHomeUserName
        self.plexHomeUserAccountID = plexHomeUserAccountID
        self.plexHomeUserRequiresPIN = plexHomeUserRequiresPIN
        self.plexHomeUserAvatarURL = plexHomeUserAvatarURL
        self.plexHomeUserBindings = plexHomeUserBindings
        self.avatarImageURL = avatarImageURL
        self.avatarPhotoSource = avatarPhotoSource
        self.avatarEmoji = avatarEmoji
        self.avatarEmojiColorIndex = avatarEmojiColorIndex
        self.avatarPhotoChanged = avatarPhotoChanged
    }

    /// A deliberate symbol or emoji choice that a server refresh must keep.
    public var declinesServerPhoto: Bool? {
        guard avatarImageURL == nil, avatarPhotoSource == nil else { return nil }
        return avatarPhotoChanged ? true : (id == nil ? false : nil)
    }

    public func applyAvatar(to profile: inout Profile) {
        // A name or color edit must not restore a thumbnail replaced (or
        // removed) since the editor opened.
        let migratedWhileEditing = avatarPhotoSource == nil && avatarImageURL != nil && profile.avatarPhotoSource != nil
        if avatarPhotoChanged && !migratedWhileEditing
            && (avatarPhotoSource == nil || avatarPhotoSource != profile.avatarPhotoSource) {
            profile.setAvatarPhoto(avatarImageURL, source: avatarPhotoSource)
        }
        if let declinesServerPhoto { profile.avatarPhotoDeclined = declinesServerPhoto }
        profile.avatarEmoji = avatarEmoji
        profile.avatarEmojiColorIndex = avatarEmojiColorIndex
    }
}

/// Create / edit a profile's cosmetics on tvOS: name, avatar (symbol+color
/// OR an opt-in borrowed photo), and (when editing) a delete button.
///
/// Server-account membership and Plex Home-user mapping are deliberately
/// **not** in this view — they live in Settings → Servers & Libraries so
/// "what the profile looks like" is cleanly separated from "what the profile
/// can watch."
public struct ProfileEditorView: View {
    private let editingProfile: Profile?
    private let canDelete: Bool
    private let photoSourceAccounts: [Account]
    private let plexHomeUsersFetcher: (String) async -> [PlexHomeUser]
    private let onSave: (ProfileDraft) -> Void
    private let onDelete: (() -> Void)?
    private let onCancel: () -> Void
    /// When provided (and editing an existing profile), the editor **auto-saves**:
    /// every cosmetic change is pushed here live, Cancel/Save is replaced with
    /// Done + Revert, and backing out keeps the work. Hosts wire this to a
    /// cosmetics-only persistence path. `nil` keeps the classic explicit-Save
    /// flow (used for brand-new profiles and first-run setup).
    private let onLiveChange: ((ProfileDraft) -> Void)?
    /// Whether this editor owns the whole screen.
    ///
    /// True for the full-screen cover the profile picker presents. FALSE when it
    /// is pushed inside Settings, where the surrounding navigation stack hides
    /// the tab bar as the page appears — which changes the area on offer while
    /// the editor is demanding a hard 1720x960 minimum. The two cannot both be
    /// satisfied, and SwiftUI re-ran the enclosing page ~180 times a second
    /// trying: a completely frozen screen with no crash and no spinner.
    ///
    /// Declared by the host rather than measured, for the same reason the PIN
    /// scaffold's layout is: the caller knows, and the layout engine can only
    /// keep asking.
    private let ownsFullScreen: Bool
    private let isSetupStep: Bool

    // Snapshot of the values this editor opened with — drives Revert (and, in
    // the explicit-Save flow, the discard warning).
    private let initialName: String
    private let initialSymbol: String
    private let initialColorIndex: Int
    private let initialImageURL: String?
    private let initialEmoji: String?
    private let initialEmojiColorIndex: Int?
    private let initialMode: AvatarMode

    @Environment(\.themePalette) private var palette

    @State private var name: String
    @State private var avatarSymbol: String
    @State private var colorIndex: Int
    @State private var photo: EditorPhoto
    @State private var avatarEmoji: String?
    /// nil = neutral disc behind the emoji (default); a value = palette colour.
    @State private var emojiColorIndex: Int?
    @State private var avatarMode: AvatarMode
    /// The avatar this editor last applied (initially the one it opened with).
    /// Unlike the `initial…` lets, state survives the host rebuilding the editor
    /// from a profile whose photo was restored meanwhile.
    @State private var appliedAvatar: AppliedAvatar
    @State private var pickedAvatar = false
    @State private var photoCandidates: [ProfilePhotoCandidate] = []
    @State private var showDiscardConfirmation = false
    @State private var showDeleteConfirmation = false
    @Environment(\.settingsPageBackButton) private var backButton

    fileprivate struct AppliedAvatar: Equatable {
        var mode: AvatarMode
        var photo: EditorPhoto
    }

    fileprivate enum AvatarMode: Hashable {
        case symbol, emoji, photo

        var searchTarget: String {
            switch self {
            case .symbol: "profile-symbol"
            case .emoji: "profile-emoji"
            case .photo: "profile-photo"
            }
        }

        var searchFallbacks: [String] {
            [Self.symbol, .emoji, .photo].filter { $0 != self }.map(\.searchTarget)
                + (self == .photo ? ["profile-color"] : [])
                + (self == .emoji ? [] : ["profile-neutral-emoji"])
        }
    }

    /// Current tvOS version, so the emoji picker can hide glyphs the device is
    /// too old to render (they'd otherwise show as empty "tofu" boxes).
    private let osVersion = ProcessInfo.processInfo.operatingSystemVersion

    public init(
        editingProfile: Profile? = nil,
        canDelete: Bool = false,
        photoSourceAccounts: [Account] = [],
        existingColorIndices: [Int] = [],
        existingEmojiAvatars: [String] = [],
        plexHomeUsersFetcher: @escaping (String) async -> [PlexHomeUser] = { _ in [] },
        isSetupStep: Bool = false,
        onSave: @escaping (ProfileDraft) -> Void,
        onLiveChange: ((ProfileDraft) -> Void)? = nil,
        ownsFullScreen: Bool = true,
        onDelete: (() -> Void)? = nil,
        onCancel: @escaping () -> Void
    ) {
        self.editingProfile = editingProfile
        self.canDelete = canDelete
        self.photoSourceAccounts = photoSourceAccounts
        self.plexHomeUsersFetcher = plexHomeUsersFetcher
        self.onSave = onSave
        self.onLiveChange = onLiveChange
        self.ownsFullScreen = ownsFullScreen
        self.isSetupStep = isSetupStep
        self.onDelete = onDelete
        self.onCancel = onCancel

        let startName = editingProfile?.name ?? ""
        let startSymbol = editingProfile?.avatarSymbol ?? Profile.defaultAvatarSymbols[0]
        // New profiles pick the first colour not already used in the household,
        // so a lazy "just hit Save" doesn't leave everyone the same blue.
        let startColor = editingProfile?.colorIndex
            ?? Profile.suggestedColorIndex(existingColorIndices: existingColorIndices)
        let startPhoto = editingProfile?.avatarImageURL
        let normalizedPhoto = (startPhoto?.isEmpty == false) ? startPhoto : nil
        let startEmoji = editingProfile?.avatarEmoji
        var normalizedEmoji = (startEmoji?.isEmpty == false) ? startEmoji : nil
        // A brand-new profile starts on a fun *random* emoji, so simply hitting
        // Create (without opening the picker) still yields an emoji avatar
        // rather than a plain symbol.
        if editingProfile == nil, normalizedEmoji == nil {
            normalizedEmoji = Profile.randomAvatarEmoji(
                excluding: Set(existingEmojiAvatars)
            )
        }
        let startEmojiColor = editingProfile?.avatarEmojiColorIndex

        // Open in the mode that matches the profile's current avatar. A NEW
        // profile (nothing set yet) defaults to Emoji — the funnest, most
        // expressive option and the one we want people to reach for first.
        let startMode: AvatarMode
        if normalizedPhoto != nil || editingProfile?.avatarPhotoSource != nil {
            startMode = .photo
        } else if normalizedEmoji != nil {
            startMode = .emoji
        } else if editingProfile != nil {
            startMode = .symbol
        } else {
            startMode = .emoji
        }

        self.initialName = startName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.initialSymbol = startSymbol
        self.initialColorIndex = startColor
        self.initialImageURL = normalizedPhoto
        self.initialEmoji = normalizedEmoji
        self.initialEmojiColorIndex = startEmojiColor
        self.initialMode = startMode

        _name = State(initialValue: startName)
        _avatarSymbol = State(initialValue: startSymbol)
        _colorIndex = State(initialValue: startColor)
        _photo = State(initialValue: EditorPhoto(url: normalizedPhoto, source: editingProfile?.avatarPhotoSource))
        _avatarEmoji = State(initialValue: normalizedEmoji)
        _emojiColorIndex = State(initialValue: startEmojiColor)
        _avatarMode = State(initialValue: startMode)
        _appliedAvatar = State(initialValue: AppliedAvatar(
            mode: startMode, photo: EditorPhoto(url: normalizedPhoto, source: editingProfile?.avatarPhotoSource)))
    }

    private var isEditing: Bool { editingProfile != nil }
    private var saveTitle: LocalizedStringKey { isSetupStep ? "Continue" : (isEditing ? "Save" : "Create") }
    private var cancelTitle: LocalizedStringKey { isSetupStep && isEditing ? "Close" : "Cancel" }
    /// Auto-save mode: an existing profile whose host wired a live-change hook.
    private var autoSaves: Bool { isEditing && !isSetupStep && onLiveChange != nil }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !trimmedName.isEmpty }

    /// The photo URL that would actually be saved right now — only meaningful in
    /// Photo mode.
    private var effectiveImageURL: String? {
        avatarMode == .photo ? photo.url : nil
    }

    /// The emoji that would actually be saved right now — only meaningful in
    /// Emoji mode.
    private var effectiveEmoji: String? {
        avatarMode == .emoji ? avatarEmoji : nil
    }

    /// The emoji background colour that would be saved — only meaningful for an
    /// emoji avatar; nil = the neutral disc.
    private var effectiveEmojiColorIndex: Int? {
        avatarMode == .emoji ? emojiColorIndex : nil
    }

    /// Whether the colour picker is relevant for the current mode. Symbol and
    /// emoji avatars both offer a colour (emoji adds a Neutral option); a
    /// borrowed photo ignores it.
    private var colorApplies: Bool { avatarMode != .photo }

    private func symbolAccessibilityName(_ symbol: String) -> String {   // l10n:content — derived from the SF Symbol identifier
        symbol
            .replacingOccurrences(of: ".fill", with: "")
            .replacingOccurrences(of: ".inverse", with: "")
            .replacingOccurrences(of: "holdinghands", with: "holding hands")
            .replacingOccurrences(of: "gamecontroller", with: "game controller")
            .replacingOccurrences(of: "soccerball", with: "soccer ball")
            .replacingOccurrences(of: "puzzlepiece", with: "puzzle piece")
            .replacingOccurrences(of: "paintpalette", with: "paint palette")
            .replacingOccurrences(of: "pawprint", with: "paw print")
            .replacingOccurrences(of: ".", with: " ")
            .localizedCapitalized
    }

    /// The draft the current UI state represents.
    private var currentDraft: ProfileDraft {
        ProfileDraft(
            id: editingProfile?.id,
            name: trimmedName,
            avatarSymbol: avatarSymbol,
            colorIndex: colorIndex,
            linkedAccountID: editingProfile?.linkedAccountID,
            activeAccountIDs: [],
            plexHomeUserID: editingProfile?.plexHomeUserID,
            plexHomeUserName: editingProfile?.plexHomeUserName,
            plexHomeUserAccountID: editingProfile?.plexHomeUserAccountID,
            plexHomeUserRequiresPIN: editingProfile?.plexHomeUserRequiresPIN,
            plexHomeUserAvatarURL: editingProfile?.plexHomeUserAvatarURL,
            plexHomeUserBindings: editingProfile?.plexHomeUserBindings,
            avatarImageURL: effectiveImageURL,
            avatarPhotoSource: avatarMode == .photo ? photo.source : nil,
            avatarEmoji: effectiveEmoji,
            avatarEmojiColorIndex: effectiveEmojiColorIndex,
            avatarPhotoChanged: pickedAvatar || currentAvatar != appliedAvatar
        )
    }

    /// Whether any saveable field differs from what the editor opened with.
    private var isDirty: Bool {
        pickedAvatar || trimmedName != initialName
            || avatarSymbol != initialSymbol
            || colorIndex != initialColorIndex
            || effectiveImageURL != initialImageURL
            || (avatarMode == .photo ? photo.source : nil) != editingProfile?.avatarPhotoSource
            || effectiveEmoji != initialEmoji
            || effectiveEmojiColorIndex != initialEmojiColorIndex
    }

    public var body: some View {
        tvOSBody
    }


    /// Gap the two-column layout puts on each side of the preview divider.
    private static let columnGap: CGFloat = 48
    /// The picker column's own content inset, which keeps focus halos off the
    /// scroll view's edges.
    private static let pickerInset: CGFloat = 28
    /// How far an emoji rail has to reach past its own leading edge to touch the
    /// preview divider.
    ///
    /// The rail's viewport is widened by this much (and its content inset by the
    /// same amount, so nothing moves at rest). Without it the fade began at the
    /// content edge and tiles dissolved a full `columnGap + pickerInset` short of
    /// the divider, leaving them to vanish in the middle of an empty gap. Now
    /// they stay solid at rest and dissolve right against the line, as if
    /// sliding under the preview.
    private static var emojiRailDividerBleed: CGFloat { columnGap + pickerInset }
    /// Extra viewport on the trailing side, so a little more of the next emoji
    /// peeks past the fade instead of the rail ending flush with the column.
    private static let emojiRailTrailingBleed: CGFloat = 16

    private var tvOSBody: some View {
        ZStack {
            AppBackground(palette: palette).ignoresSafeArea()

            HStack(alignment: .top, spacing: Self.columnGap) {
                // Marking each column a focus SECTION makes Left/Right move
                // between columns as a whole, instead of the focus engine
                // hunting for the geometrically-nearest control. Without this,
                // once you scroll deep into the symbol wall a Left press finds
                // no colour swatch at that Y and focus just won't cross over.
                previewColumn
                    .focusSection()
                // Full-height hairline separating the fixed preview/colour
                // column from the scrolling picker.
                Rectangle()
                    .fill(palette.cardBorder)
                    .frame(width: 1)
                    .frame(maxHeight: .infinity)
                pickerColumn
                    .focusSection()
            }
            .padding(.horizontal, 72)
            .padding(.vertical, 24)
        }
        // Only when this editor owns the screen. Imposed inside Settings, where
        // the stack is concurrently hiding the tab bar, it makes the layout
        // unsatisfiable and the page spins — see `ownsFullScreen`.
        .frame(
            minWidth: ownsFullScreen ? 1720 : nil,
            minHeight: ownsFullScreen ? 960 : nil
        )
        // A sheet doesn't inherit the colour scheme the app pushes down at the
        // root, so semantic colours (.primary/.secondary, materials, the default
        // TextField text) would render for the *system* scheme — invisible when
        // it disagrees with the editor's own themed background. Re-assert the
        // active theme's scheme here so everything resolves correctly.
        .environment(\.colorScheme, palette.isLight ? .light : .dark)
        .task(id: photoSourceAccounts) { await loadPhotoCandidates() }
        // Live auto-save (existing profiles): push every cosmetic change through.
        .onChange(of: currentDraft) { _, draft in
            if autoSaves { applyLive(draft) }
        }
        // Menu/back: in auto-save mode nothing is lost, so just close. In the
        // explicit-Save flow, warn before discarding unsaved edits.
        .onExitCommand(perform: handleExit)
        .alert("Discard changes?", isPresented: $showDiscardConfirmation) {
            Button("Discard", role: .destructive, action: onCancel)
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("You've made changes that haven't been saved. Going back now will lose them.")
        }
        .alert("Delete this profile?", isPresented: $showDeleteConfirmation) {
            Button("Delete Profile", role: .destructive) { onDelete?() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Deleting removes this profile's preferences (theme, subtitles, spoilers, Trakt) and which servers it includes. Signed-in server accounts stay in the household pool.")
        }
    }

    /// In auto-save mode: **Done** (just close —
    /// everything is already saved) + **Revert All Changes** (one press restores
    /// exactly how the profile was when you opened it). In explicit-Save mode
    /// (new profile / first-run): **Cancel** + **Save**. Scrolls with the page.
    private var headerRow: some View {
        HStack(alignment: .center, spacing: 20) {
            if let backButton {
                backButton.fixedSize()
            }
            if canDelete, onDelete != nil {
                deleteButton
            }
            Spacer(minLength: 24)
            if autoSaves {
                Button("Revert All Changes", action: revertAll)
                    .plozzGlassPillButton()
                    .disabled(!isDirty)
                Button("Done", action: onCancel)
                    .plozzGlassPillButton(isSelected: true)
            } else {
                Button(cancelTitle, action: attemptCancel)
                    .plozzGlassPillButton()
                Button(saveTitle, action: save)
                    .plozzGlassPillButton(isSelected: true)
                    .disabled(!canSave)
            }
        }
        .controlSize(.regular)
        .focusSection()
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("Delete Profile", systemImage: "trash")
        }
        .labelStyle(.iconOnly)
        .plozzGlassPillButton(shape: .circle)
        .buttonBorderShape(.circle)
    }


    // MARK: Exit / discard / revert

    private var currentAvatar: AppliedAvatar {
        AppliedAvatar(mode: avatarMode,
                      photo: EditorPhoto(url: effectiveImageURL, source: avatarMode == .photo ? photo.source : nil))
    }

    private func avatarSelection<Value>(_ binding: Binding<Value>) -> Binding<Value> {
        Binding(get: { binding.wrappedValue }, set: {
            pickedAvatar = true
            binding.wrappedValue = $0
        })
    }

    private func applyLive(_ draft: ProfileDraft) {
        onLiveChange?(draft)
        if draft.avatarPhotoChanged {
            appliedAvatar = currentAvatar
            pickedAvatar = false
        }
    }

    private func handleExit() {
        // Auto-save mode: work is already persisted, so backing out just closes.
        if autoSaves { onCancel() } else { attemptCancel() }
    }

    private func attemptCancel() {
        if isSetupStep, isEditing, canSave, let onLiveChange {
            if isDirty { applyLive(currentDraft) }
            onCancel()
        } else if isDirty {
            showDiscardConfirmation = true
        } else {
            onCancel()
        }
    }

    /// Restore every field to the snapshot the editor opened with — a single,
    /// all-at-once revert (not a step-by-step undo). In auto-save mode the
    /// `onChange` above then persists the restored values.
    private func revertAll() {
        name = initialName
        avatarSymbol = initialSymbol
        colorIndex = initialColorIndex
        photo = EditorPhoto(url: initialImageURL, source: editingProfile?.avatarPhotoSource)
        avatarEmoji = initialEmoji
        emojiColorIndex = initialEmojiColorIndex
        avatarMode = initialMode
    }

    // MARK: Left column — always-visible live preview + colour


    private var previewColumn: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(spacing: 18) {
                Text("PREVIEW")
                    .font(.caption.weight(.bold))
                    .tracking(3)
                    .foregroundStyle(palette.secondaryText)

                // Roughly the size the avatar actually renders at elsewhere —
                // enough to judge the choice without dominating the screen.
                ProfileAvatarView(profile: previewProfile, size: 160)
                    .shadow(color: .black.opacity(0.3), radius: 20, y: 10)

                previewName
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(palette.primaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)

                Text(previewSubtitle)
                    .font(.headline)
                    .foregroundStyle(palette.secondaryText)
            }
            .frame(maxWidth: .infinity)

            // Colour lives here — high up beside the live preview, not buried at
            // the bottom of the scrolling picker — so it reads as prominent and
            // you can watch the avatar recolour as you pick. Symbol AND emoji
            // avatars sit on the coloured disc; a borrowed photo ignores it.
            if colorApplies {
                colorSection
            }
        }
        .frame(width: 460, alignment: .leading)
    }


    private var previewProfile: Profile {
        Profile(
            id: editingProfile?.id ?? "preview",
            name: trimmedName,
            avatarSymbol: avatarSymbol,
            colorIndex: colorIndex,
            avatarImageURL: effectiveImageURL,
            avatarEmoji: effectiveEmoji,
            avatarEmojiColorIndex: effectiveEmojiColorIndex
        )
    }

    private var previewName: Text {
        guard trimmedName.isEmpty else { return Text(verbatim: trimmedName) }
        return isEditing ? Text("Profile") : Text("New Profile")
    }

    private var previewSubtitle: LocalizedStringResource {
        switch avatarMode {
        case .photo:
            return effectiveImageURL != nil ? "Borrowed photo" : "No photo chosen yet"
        case .emoji:
            return "Emoji avatar"
        case .symbol:
            return "Symbol avatar"
        }
    }

    // MARK: Right column — scrolling editor


    private var pickerColumn: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                SettingsPageHeader(Text(isEditing ? "Edit Profile" : "New Profile"))
                    .environment(\.settingsPageBackButton, nil)
                headerRow
                nameSection
                avatarSection
            }
            // Breathing room so the tiles' focus halos + shadows are never
            // clipped by the scroll view's edges.
            .padding(.horizontal, Self.pickerInset)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollClipDisabled()
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Name")
            ProfileNameField(name: $name)
        }
    }

    private var avatarSection: some View {
        VStack(alignment: .leading, spacing: 24) {
            sectionHeader("Avatar")
            // A clear, legible mode switch — so it's obvious emoji and photo are
            // even options — instead of the old low-contrast segmented control.
            SettingsOptionPicker(
                options: [AvatarMode.emoji, AvatarMode.photo, AvatarMode.symbol],
                selection: avatarSelection($avatarMode),
                icon: { mode in
                    switch mode {
                    case .emoji: return "face.dashed"
                    case .photo: return "photo.fill"
                    case .symbol: return "face.smiling"
                    }
                },
                title: { mode in
                    switch mode {
                    case .emoji: return "Emoji"
                    case .photo: return "Photo"
                    case .symbol: return "Symbol"
                    }
                }
            )
            .settingsSearchAnchor("profile-avatar-mode", fallbackFor: avatarMode.searchFallbacks)

            switch avatarMode {
            case .symbol: symbolCategoriesSection.settingsSearchAnchor("profile-symbol")
            case .emoji: emojiCategoriesSection.settingsSearchAnchor("profile-emoji")
            case .photo: photoSection.settingsSearchAnchor("profile-photo")
            }
        }
    }

    // MARK: Symbols

    private var symbolCategoriesSection: some View {
        VStack(alignment: .leading, spacing: 28) {
            ForEach(Profile.avatarSymbolCategories) { category in
                VStack(alignment: .leading, spacing: 16) {
                    categoryHeader(category.title)
                    symbolRows(for: category.symbols)
                }
            }
        }
    }

    /// Renders a category's symbols as eager rows of 8. Deliberately NOT a
    /// `LazyVGrid`: a lazy grid rebuilds cells as they enter/leave the viewport,
    /// so a row would blank out ("disappear then reappear") as it scrolled near
    /// the dialog's top edge. A plain `VStack`/`HStack` keeps every tile built,
    /// and fixing 8 per row means each 8-symbol category is exactly one clean
    /// line.
    @ViewBuilder
    private func symbolRows(for symbols: [String]) -> some View {
        let perRow = 8
        let rows = stride(from: 0, to: symbols.count, by: perRow).map {
            Array(symbols[$0..<min($0 + perRow, symbols.count)])
        }
        VStack(spacing: 18) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 18) {
                    ForEach(row, id: \.self) { symbol in
                        symbolTile(symbol).frame(maxWidth: .infinity)
                    }
                    // Hold column width on a partial last row so its tiles keep
                    // the same size as full rows instead of stretching.
                    if row.count < perRow {
                        ForEach(0..<(perRow - row.count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    private func symbolTile(_ symbol: String) -> some View {
        let isSelected = symbol == avatarSymbol
        let diameter: CGFloat = 92
        return Button {
            pickedAvatar = true
            avatarSymbol = symbol
        } label: {
            ZStack {
                // Theme-aware resting surface (never a stray white material):
                // the selected tile fills with the chosen avatar colour exactly
                // as it will render, otherwise a subtle themed card circle.
                Circle().fill(isSelected
                    ? AnyShapeStyle(ProfileTileColor.color(forIndex: colorIndex))
                    : AnyShapeStyle(palette.cardSurface))
                Image(systemName: symbol)
                    .font(.system(size: 46, weight: .semibold))
                    // On the selected coloured disc the glyph adapts to the
                    // colour (dark on white/yellow, white on dark) so it stays
                    // legible; unselected uses the theme's primary text.
                    .foregroundStyle(isSelected
                        ? ProfileTileColor.legibleForeground(forIndex: colorIndex)
                        : palette.primaryText)
            }
            .frame(width: diameter, height: diameter)
            .overlay { Circle().strokeBorder(palette.cardBorder, lineWidth: 1) }
            .overlay(alignment: .bottomTrailing) { selectionBadge(isSelected) }
        }
        .plozzCardFocusButtonStyle(
            CircularSelectionButtonStyle(diameter: diameter), cornerRadius: diameter / 2,
            contentSuppliesProjection: true
        )
        .plozzCircularFocusStyle()
        .accessibilityLabel(Text(symbolAccessibilityName(symbol)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: Emoji

    private var emojiCategoriesSection: some View {
        VStack(alignment: .leading, spacing: 28) {
            ForEach(Profile.avatarEmojiCategories) { category in
                // Hide glyphs the current tvOS is too old to draw (they'd render
                // as empty boxes); skip a category that ends up empty.
                let available = category.availableEmojis(
                    osMajor: osVersion.majorVersion,
                    osMinor: osVersion.minorVersion
                ).map(\.value)
                if !available.isEmpty {
                    VStack(alignment: .leading, spacing: 16) {
                        categoryHeader(category.title)
                        emojiRows(for: available)
                    }
                }
            }
        }
    }

    /// One eager horizontal rail per category. Eager construction avoids the
    /// focus-time blanking a lazy stack caused near the outer vertical scroll
    /// view's edges, while horizontal scrolling lets categories grow freely.
    @ViewBuilder
    private func emojiRows(for emojis: [String]) -> some View {
        let shadowClearance =
            PlozzTheme.Metrics.railShadowLiftAllowance
            + PlozzTheme.Metrics.railShadowFixedExtent
        ScrollView(.horizontal) {
            HStack(spacing: 18) {
                ForEach(emojis, id: \.self) { emoji in
                    emojiTile(emoji)
                }
            }
            // Inset by exactly the amount the viewport is widened below, so the
            // resting position is unchanged and the gap beside the divider is
            // preserved — only the scrolled-away edge moves.
            .padding(.leading, Self.emojiRailDividerBleed)
            .padding(.vertical, shadowClearance)
        }
        .horizontalEdgeFadeMask(
            fadeWidth: 28,
            verticalOverhang: shadowClearance
        )
        // Negative padding proposes a WIDER viewport to the scroll view and
        // shifts it left, without changing the width this rail reports to the
        // column. That puts the mask's leading fade on the divider itself.
        .padding(.leading, -Self.emojiRailDividerBleed)
        // No matching content inset on this side: the point is to let the rail
        // run further right, so more of the next emoji shows before it fades.
        .padding(.trailing, -Self.emojiRailTrailingBleed)
        // Same pattern as Home's media rows: expand the clipped viewport around
        // focused content, then cancel that extra room from layout so category
        // spacing remains unchanged.
        .padding(.vertical, 12 - shadowClearance)
    }

    private func emojiTile(_ emoji: String) -> some View {
        let isSelected = emoji == avatarEmoji
        let diameter: CGFloat = 92
        return Button {
            pickedAvatar = true
            avatarEmoji = emoji
        } label: {
            ZStack {
                // The picker keeps a calm neutral disc; the actual background
                // (neutral or a chosen colour) is set in the Colour section and
                // shown live in the preview.
                Circle().fill(palette.cardSurface)
                Text(emoji)
                    .font(.system(size: 44))
            }
            .frame(width: diameter, height: diameter)
            .overlay { Circle().strokeBorder(palette.cardBorder, lineWidth: 1) }
            .overlay(alignment: .bottomTrailing) { selectionBadge(isSelected) }
        }
        .plozzCardFocusButtonStyle(
            CircularSelectionButtonStyle(diameter: diameter), cornerRadius: diameter / 2,
            contentSuppliesProjection: true
        )
        .plozzCircularFocusStyle()
        .accessibilityLabel(Text("Emoji \(emoji)"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
    /// selected after focus moves away.
    @ViewBuilder
    private func selectionBadge(_ isSelected: Bool) -> some View {
        if isSelected {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34, weight: .bold))
                .symbolRenderingMode(.palette)
                // Check glyph first, accent circle behind it. The accent is
                // monochrome, so the glyph takes the palette's inverse rather
                // than a hardcoded white that would disappear on a white circle.
                .foregroundStyle(palette.onAccent, palette.accent)
                .background(Circle().fill(.white).padding(5))
                .offset(x: 4, y: 4)
        }
    }

    // MARK: Colors

    private var colorSection: some View {
        // Fixed 8-wide grid so rows are always even (40 colours = 5 clean rows),
        // rather than an adaptive grid that leaves a ragged last row.
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 8)
        let emojiMode = avatarMode == .emoji
        return VStack(alignment: .leading, spacing: 16) {
            sectionHeader("Color")
            // Emoji avatars default to a neutral disc (colours often clash with a
            // multicolour emoji), so Emoji mode offers a distinct "No color"
            // option on its own line — kept out of the grid so the colour rows
            // stay even.
            if emojiMode {
                HStack(spacing: 12) {
                    neutralSwatch
                    Text("No color")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(palette.secondaryText)
                    Spacer(minLength: 0)
                }
            }
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(0..<ProfileTileColor.palette.count, id: \.self) { index in
                    colorSwatch(index, emojiMode: emojiMode)
                }
            }
        }
    }

    /// The "no colour" option for emoji avatars — a theme neutral disc that maps
    /// to `emojiColorIndex == nil`.
    private var neutralSwatch: some View {
        ColorSwatchButton(
            title: "Neutral background", color: .gray.opacity(0.35), foreground: .white,
            isSelected: emojiColorIndex == nil, unselectedSymbol: "slash.circle"
        ) {
            emojiColorIndex = nil
        }
        .settingsSearchAnchor("profile-neutral-emoji", fallbackFor: emojiColorIndex == nil ? ["profile-color"] : [])
    }

    private func colorSwatch(_ index: Int, emojiMode: Bool) -> some View {
        // In emoji mode the colour choice writes emojiColorIndex; for symbols it
        // writes colorIndex.
        let isSelected = emojiMode ? (emojiColorIndex == index) : (index == colorIndex)
        return ColorSwatchButton(
            title: ProfileTileColor.accessibilityName(forIndex: index),
            color: ProfileTileColor.color(forIndex: index),
            foreground: ProfileTileColor.legibleForeground(forIndex: index),
            isSelected: isSelected
        ) {
            if emojiMode { emojiColorIndex = index } else { colorIndex = index }
        }
        .settingsSearchAnchor(isSelected ? "profile-color" : "profile-color-option-\(index)")
    }

    // MARK: Photos

    /// Grid of borrowable photos sourced from signed-in legacy media server users and
    /// Plex Home users that have a *real* photo (provider default silhouettes
    /// are filtered out upstream — see `ProfilePhotoCandidate`). Tapping one
    /// stamps its URL onto the draft's `avatarImageURL`.
    @ViewBuilder
    private var photoSection: some View {
        if photoCandidates.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Label("No photos to borrow yet", systemImage: "photo.on.rectangle")
                    .font(.headline)
                    .foregroundStyle(palette.primaryText)
                Button {
                    avatarMode = .symbol
                } label: {
                    Label("Use a symbol instead", systemImage: "face.smiling")
                        .font(.headline)
                }
                .plozzGlassPillButton()
                .focusEffectDisabled()
                .padding(.top, 6)
            }
            .padding(.vertical, 8)
        } else {
            let columns = [GridItem(.adaptive(minimum: 150, maximum: 184), spacing: 26)]
            LazyVGrid(columns: columns, spacing: 26) {
                ForEach(photoCandidates) { candidate in
                    photoTile(candidate)
                }
            }
        }
    }

    /// A borrowable-photo tile: a round photo styled exactly like the symbol /
    /// emoji / colour tiles (the shared `CircularSelectionButtonStyle`, which
    /// owns focus and draws our single circular halo — no stray `.plain` tvOS
    /// platter behind it), with the source labelled beneath the button.
    private func photoTile(_ candidate: ProfilePhotoCandidate) -> some View {
        let isSelected = photo.matches(candidate)
        let diameter: CGFloat = 128
        return VStack(spacing: 10) {
            Button {
                photo = EditorPhoto(candidate)
            } label: {
                ZStack {
                    Circle().fill(palette.cardSurface)
                    FallbackAsyncImage(urls: [candidate.imageURL], variant: .posterCard) {
                        Image(systemName: "person.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(palette.secondaryText)
                    }
                    .frame(width: diameter, height: diameter)
                    .clipShape(Circle())
                }
                .frame(width: diameter, height: diameter)
                .overlay { Circle().strokeBorder(palette.cardBorder, lineWidth: 1) }
                .overlay(alignment: .bottomTrailing) { selectionBadge(isSelected) }
            }
            .plozzCardFocusButtonStyle(
                CircularSelectionButtonStyle(diameter: diameter), cornerRadius: diameter / 2,
                contentSuppliesProjection: true
            )
            .plozzCircularFocusStyle()
            .accessibilityLabel(Text("Photo from \(candidate.detailLabel)"))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)

            VStack(spacing: 2) {
                Text(candidate.providerLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primaryText)
                Text(candidate.detailLabel)
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
    }

    // MARK: Section headers

    /// L1 section label — uppercase, tracked, and secondary (the shared settings
    /// section-header idiom) but with an explicit theme-aware colour so it stays
    /// legible in every theme even inside a sheet (a bare `.secondary` resolves
    /// to the wrong scheme here).
    private func sectionHeader(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .textCase(.uppercase)
            .font(.subheadline.weight(.bold))
            .tracking(1.8)
            .foregroundStyle(palette.secondaryText)
    }

    /// L2 sub-group label (the symbol categories). Sentence-case and a step
    /// smaller than an L1 section header so it nests *under* "Avatar" instead of
    /// competing with it. Theme-aware colour for the same sheet reason.
    private func categoryHeader(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(palette.secondaryText)
    }


    private func loadPhotoCandidates() async {
        // Pull Plex Home users for every signed-in Plex account in parallel
        // so the photo grid has every borrowable face on first render.
        let plexAccounts = photoSourceAccounts.filter { $0.server.provider == .stremio }
        var plexHomeUsersByAccount: [String: [PlexHomeUser]] = [:]
        await withTaskGroup(of: (String, [PlexHomeUser]).self) { group in
            for account in plexAccounts {
                let id = account.id
                let fetcher = plexHomeUsersFetcher
                group.addTask { (id, await fetcher(id)) }
            }
            for await (id, users) in group {
                plexHomeUsersByAccount[id] = users
            }
        }
        let candidates = ProfilePhotoCandidate.make(
            accounts: photoSourceAccounts,
            plexHomeUsersByAccount: plexHomeUsersByAccount
        )
        guard !Task.isCancelled else { return }
        photoCandidates = candidates
    }

    private func save() {
        // `currentDraft` already carries the cosmetic values plus the preserved
        // non-cosmetic fields (membership / Plex mapping), so callers on the
        // single `saveProfile(draft)` path never wipe them.
        onSave(currentDraft)
    }
}

private struct ProfileNameField: View {
    @Binding var name: String

    var body: some View {
        field
    }

    private var field: some View {
        TextField("Profile name", text: $name)
            .textContentType(.name)
            .autocorrectionDisabled()
            .accessibilityLabel(Text("Profile name"))
            .accessibilityIdentifier("profile-name-input").settingsSearchAnchor("profile-name")
    }
}


#endif
