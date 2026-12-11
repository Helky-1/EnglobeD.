#if canImport(SwiftUI)
    import SwiftUI
    import CoreModels
    import CoreUI

    public extension View {
        func homeEditorSnapshot(_ snapshot: any HomeContentSnapshotProviding) -> some View {
            environment(\.homeContentSnapshot, snapshot)
                .environment(\.upcomingRowPreview, { title, releases, layout, spoilers, isShowcase in
                    AnyView(UpcomingHomeRow(
                        title: title, releases: releases, layout: layout, spoilers: spoilers,
                        isShowcase: isShowcase, onSeeAll: nil
                    ).homePreviewPresentation(isShowcase: isShowcase))
                })
        }

        func refreshHomeAtEpisodeRelease(
            _ model: HomeViewModel, visibility: HomeLibraryVisibility, isVisible: Bool
        ) -> some View {
            background {
                if isVisible {
                    HomeEpisodeReleaseObserver(model: model, visibility: visibility)
                        .id(ObjectIdentifier(model))
                }
            }
        }
    }

    private struct HomeEpisodeReleaseObserver: View {
        let model: HomeViewModel
        let visibility: HomeLibraryVisibility
        var body: some View {
            let boundary = model.nextEpisodeBoundary(for: visibility)
            Color.clear.frame(width: 0, height: 0)
                .task(id: boundary) {
                    guard let boundary else { return }
                    do {
                        try await Task.sleep(for: .seconds(max(0, boundary.timeIntervalSinceNow)))
                    } catch { return }
                    guard !Task.isCancelled else { return }
                    model.recheckEpisodeRelease(at: boundary, for: visibility)
                }
        }
    }

    public struct UpcomingView<TrailingToolbar: ToolbarContent>: View {
        @Bindable private var model: UpcomingFeedModel
        @Environment(\.themePalette) private var palette
        @Environment(\.plozzMetrics) private var metrics
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var agendaSize = CGSize.zero
        @State private var dateScrollRequest: UUID?
            @Environment(\.plozzNavigationContentInset) private var navigationInset
            @Environment(\.plozzTopNavigationContentInsets) private var topNavigationInsets
            @State private var didChooseCalendarDate = false
            @State private var dateFocusRequest: UUID?
            @State private var displayedWeek = Calendar.current.startOfDay(for: Date())
            @State private var headerHeight: CGFloat = 0
            @FocusState private var calendarIsFocused: Bool
        @State private var selectedDay = Calendar.current.startOfDay(for: Date())
        @State private var showingCalendar = false
        private let interval: DateInterval
        private let trailingToolbar: TrailingToolbar

        public init(
            model: UpcomingFeedModel, interval: DateInterval,
            @ToolbarContentBuilder trailingToolbar: () -> TrailingToolbar
        ) {
            self.model = model
            self.interval = interval
            self.trailingToolbar = trailingToolbar()
        }

        public init(model: UpcomingFeedModel, interval: DateInterval)
        where TrailingToolbar == ToolbarItemGroup<EmptyView> {
            self.model = model
            self.interval = interval
            // EmptyView itself only conforms to ToolbarContent on OS 27 and later.
            self.trailingToolbar = ToolbarItemGroup(placement: .topBarTrailing) { EmptyView() }
        }

        public var body: some View {
            let visibleReleases = upcomingAgendaReleases(model.visibleReleases)
            ScrollViewReader { proxy in
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top, spacing: 0) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 20) {
                                HStack {
                                    Text("Upcoming").font(.title.bold())
                                    Spacer()
                                    toolbarControls
                                }
                                .plozzActionButton(role: .secondary)
                                .focusSection()
                                .navigationEntryFocus(.fallback)
                                .id("upcoming.header")
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                                UpcomingTVAgenda(
                                    model: model,
                                    selectedDay: Binding(get: { selectedDay }, set: requestDateScroll),
                                    displayedWeek: $displayedWeek,
                                    interval: calendarInterval, hasReleases: !visibleReleases.isEmpty,
                                    minimumLastDayHeight: visibleReleases.isEmpty
                                        ? max(0, agendaHeight - headerHeight - 20) : agendaHeight,
                                    contentWidth: agendaContentWidth,
                                    focusRequest: dateFocusRequest,
                                    onFocusRequestHandled: { request in
                                        if dateFocusRequest == request { dateFocusRequest = nil }
                                    }
                                )
                            }
                            .padding(.vertical)
                            .padding(.horizontal, PlozzTheme.Metrics.screenPadding + metrics.railShadowClearance)
                        }
                        .frame(maxWidth: .infinity)
                        .navigationEntryFocus(model.isLoading && visibleReleases.isEmpty ? .pending : nil)
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { agendaSize = $0 }
                        // Reserve focus lift inside the scroll clip without moving the row keyline.
                        .padding(.horizontal, -metrics.railShadowClearance)
                        .task(id: dateScrollRequest) {
                            guard let request = dateScrollRequest else { return }
                            await Task.yield()
                            guard !Task.isCancelled, dateScrollRequest == request else { return }
                            if model.visibleReleases.contains(where: { $0.date >= selectedDay }) {
                                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                                    proxy.scrollTo(selectedDay, anchor: .top)
                                }
                            } else {
                                proxy.scrollTo("upcoming.header", anchor: .top)
                                calendarIsFocused = true
                            }
                        }
                    }
                    if model.lastHiddenTitle != nil {
                        Button("Undo hide", action: model.undoHide)
                            .padding(.horizontal, PlozzTheme.Metrics.screenPadding)
                    }
                }
                .padding(.leading, navigationInset)
                .padding(.top, topNavigationInsets.top)
                .tint(palette.primaryText)
                .onAppear { model.refreshIfStale() }
                .sheet(isPresented: $showingCalendar, onDismiss: {
                    if didChooseCalendarDate {
                        didChooseCalendarDate = false
                        requestDateScroll(to: selectedDay)
                    }
                }) {
                    UpcomingCalendar(selectedDay: Binding(
                        get: { selectedDay },
                        set: {
                            selectedDay = Calendar.current.startOfDay(for: $0)
                            didChooseCalendarDate = true
                        }
                    ), interval: calendarInterval)
                }
            }
        }

        private var calendarButton: some View {
            Button("Calendar", systemImage: "calendar") {
                showingCalendar = true
            }
            .labelStyle(.iconOnly)
            .accessibilityLabel(calendarActionTitle)
            .accessibilityValue(Text(selectedDay, format: .dateTime.month().day()))
            .accessibilityIdentifier("upcoming.calendar")
            .help(calendarActionTitle)
            .focused($calendarIsFocused)
        }

        private var agendaHeight: CGFloat {
            max(0, agendaSize.height - 32)
        }

        private var agendaContentWidth: CGFloat {
            max(0, agendaSize.width - 2 * (PlozzTheme.Metrics.screenPadding + metrics.railShadowClearance))
        }

        private func requestDateScroll(to day: Date) {
            selectedDay = Calendar.current.startOfDay(for: day)
            displayedWeek = selectedDay
            let hasDestination = model.visibleReleases.contains { $0.date >= selectedDay }
            dateFocusRequest = hasDestination ? UUID() : nil
            dateScrollRequest = UUID()
        }

        private var calendarInterval: DateInterval {
            DateInterval(
                start: min(interval.end, max(interval.start, Calendar.current.startOfDay(for: Date()))),
                end: interval.end
            )
        }


        private var calendarActionTitle: Text {
            return Text("Calendar")
        }


            private var toolbarControls: some View {
                HStack(spacing: 20) {
                    calendarButton
                    UpcomingFilterMenu(model: model)
                }
            }
    }

    private struct UpcomingTVAgenda: View {
        let model: UpcomingFeedModel
        @Binding var selectedDay: Date
        @Binding var displayedWeek: Date
        let interval: DateInterval
        let hasReleases: Bool
        let minimumLastDayHeight: CGFloat
        let contentWidth: CGFloat
        let focusRequest: UUID?
        let onFocusRequestHandled: (UUID) -> Void
        @Environment(\.plozzMetrics) private var metrics
        @State private var weekHeight: CGFloat = 0

        var body: some View {
            VStack(alignment: .leading, spacing: metrics.rowSpacing) {
                UpcomingWeekCalendar(selectedDay: $selectedDay, displayedWeek: $displayedWeek, interval: interval)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { weekHeight = $0 }
                if hasReleases {
                    UpcomingAgenda(
                        model: model, selectedDay: selectedDay,
                        minimumLastDayHeight: minimumLastDayHeight, contentWidth: contentWidth,
                        focusRequest: focusRequest, onFocusRequestHandled: onFocusRequestHandled
                    )
                } else {
                    UpcomingFeedStatus(model: model)
                        .frame(
                            maxWidth: .infinity,
                            minHeight: max(0, minimumLastDayHeight - weekHeight - metrics.rowSpacing)
                        )
                }
            }
        }
    }

    private func upcomingAgendaReleases(_ releases: [UpcomingRelease]) -> [UpcomingRelease] {
        let today = Calendar.current.startOfDay(for: Date())
        return releases.filter { $0.date >= today }
    }

    private struct UpcomingFeedStatus: View {
        let model: UpcomingFeedModel
        @Environment(\.plozzSeerConnected) private var seerConnected

        var body: some View {
            let releases = upcomingAgendaReleases(model.releases)
            let visibleReleases = upcomingAgendaReleases(model.visibleReleases)
            if model.isLoading {
                ProgressView("Updating releases")
            } else if releases.isEmpty, model.failedSourceCount > 0 {
                ContentUnavailableView {
                    Label("Couldn't load releases", systemImage: "exclamationmark.triangle")
                } actions: {
                    Button("Retry") { model.refreshRevision += 1 }
                        .accessibilityIdentifier("upcoming.retry")
                }
                .plozzActionButton(role: .secondary)
            } else if !releases.isEmpty, visibleReleases.isEmpty {
                ContentUnavailableView {
                    Label("No matching releases", systemImage: "line.3.horizontal.decrease")
                } actions: {
                    if model.filters != UpcomingFilters() {
                        Button("Reset filters") { model.filters = UpcomingFilters() }
                            .accessibilityIdentifier("upcoming.resetFilters")
                    }
                    if !model.hiddenTitles.isEmpty {
                        Button("Restore hidden titles", action: model.restoreHiddenTitles)
                            .accessibilityIdentifier("upcoming.restoreHidden")
                    }
                }
                .plozzActionButton(role: .secondary)
            } else if model.failedSourceCount > 0 {
                HStack {
                    Text("Some sources couldn't refresh.").foregroundStyle(.secondary)
                    Button("Retry") { model.refreshRevision += 1 }
                }
            } else if visibleReleases.isEmpty {
                ContentUnavailableView(
                    "Nothing upcoming yet", systemImage: "calendar",
                    description: seerConnected
                        ? Text("Shows and movies you watch, watchlist, or request appear here.")
                        : Text("Shows and movies you watch or watchlist appear here.")
                )
            }
        }
    }

    private struct UpcomingFilterMenu: View {
        @Bindable var model: UpcomingFeedModel

        var body: some View {
            Menu {
                Picker("Type", selection: $model.filters.mediaType) {
                    ForEach(UpcomingFilters.MediaType.allCases, id: \.self) {
                        Text($0.title).tag($0)
                    }
                }
                Section {
                    ForEach(UpcomingInterest.allCases, id: \.self) { interest in
                        Toggle(
                            interest.title,
                            isOn: Binding(
                                get: { model.filters.interests.contains(interest) },
                                set: { enabled in
                                    if enabled {
                                        model.filters.interests.insert(interest)
                                    } else {
                                        model.filters.interests.remove(interest)
                                    }
                                }
                            ))
                    }
                }
                Toggle("Season premieres only", isOn: $model.filters.premieresOnly)
                Toggle("Hide watched movies", isOn: $model.filters.hideWatchedMovies)
                Button("Reset filters") { model.filters = UpcomingFilters() }
                if !model.hiddenTitles.isEmpty {
                    Button("Restore hidden titles", action: model.restoreHiddenTitles)
                }
                Button("Refresh") { model.refreshRevision += 1 }
            } label: {
                Label("Filters", systemImage: "line.3.horizontal.decrease")
                    .labelStyle(.iconOnly)
            }
            .accessibilityIdentifier("upcoming.filters")
            .help("Filters")
        }
    }

    struct UpcomingAgenda: View {
        let model: UpcomingFeedModel
        let selectedDay: Date
        let minimumLastDayHeight: CGFloat
        let contentWidth: CGFloat
        var focusRequest: UUID?
        var onFocusRequestHandled: ((UUID) -> Void)?
        @Environment(\.plozzMetrics) private var metrics
        @Environment(\.plozzCardStyle) private var cardStyle

        var body: some View {
            let calendar = Calendar.current
            let groups = Dictionary(grouping: upcomingAgendaReleases(model.visibleReleases)) { calendar.startOfDay(for: $0.date) }
                let days = Set(groups.keys).union([selectedDay]).sorted()
                let visibleDays = days.filter { $0 >= calendar.startOfDay(for: Date()) }
                let spacing = metrics.cardSpacing
                let gridMetrics = metrics
                let width = metrics.portraitRowSlotWidth(
                    viewportWidth: contentWidth, leadingInset: 0, cardStyle: cardStyle
                )
                let columns = [GridItem(.adaptive(minimum: width, maximum: width), spacing: spacing, alignment: .topLeading)]
            VStack(alignment: .leading, spacing: 20) {
                dateGroups(visibleDays, groups: groups, columns: columns, metrics: gridMetrics, width: width)
                refreshError
            }
        }

        @ViewBuilder
        private var refreshError: some View {
            if !model.isLoading, model.failedSourceCount > 0 {
                UpcomingFeedStatus(model: model).frame(maxWidth: .infinity)
            }
        }

        @ViewBuilder
        private func dateGroups(
            _ days: [Date], groups: [Date: [UpcomingRelease]],
            columns: [GridItem], metrics: PlozzMetrics, width: CGFloat
        ) -> some View {
            LazyVStack(alignment: .leading, spacing: metrics.rowSpacing) {
                dateGroupContent(days, groups: groups, columns: columns, metrics: metrics, width: width)
            }
            .focusSection()
        }

        private func dateGroupContent(
            _ days: [Date], groups: [Date: [UpcomingRelease]],
            columns: [GridItem], metrics: PlozzMetrics, width: CGFloat
        ) -> some View {
            let focusTargetID = model.visibleReleases.first { $0.date >= selectedDay }?.id
            return ForEach(days, id: \.self) { day in
                Group {
                    MediaRowSection(title: dayTitle(day), leadingInset: 0) {
                        if let releases = groups[day], !releases.isEmpty {
                            MediaRowScroll(
                                metrics: metrics,
                                leadingInset: metrics.cardRowLeadingPadding(0, cardStyle: cardStyle),
                                trailingInset: PlozzTheme.Metrics.screenPadding
                            ) {
                                ForEach(releases) { release in
                                    UpcomingReleaseCard(
                                        release: release,
                                        focusRequest: release.id == focusTargetID ? focusRequest : nil,
                                        onFocusRequestHandled: onFocusRequestHandled
                                    )
                                        .frame(width: width)
                                        .contextMenu { Button("Hide title") { model.hide(release) } }
                                        .navigationEntryFocus(day >= selectedDay ? .content : nil)
                                }
                            }
                            .padding(.top, metrics.railTopClearanceOffset)
                            .padding(.bottom, metrics.railBottomClearanceOffset)
                        }
                    }
                    .environment(\.plozzNavigationContentInset, 0)
                }
                .environment(\.plozzCardCaptionView, .home)
                .frame(minHeight: day == days.last ? minimumLastDayHeight : 0, alignment: .top)
                .frame(maxWidth: .infinity, alignment: .leading)
                .focusSection()
                .id(day)
            }
        }

        private func dayTitle(_ day: Date) -> Text {
            let calendar = Calendar.current
            if calendar.isDateInToday(day) { return Text("Today") }
            if calendar.isDateInTomorrow(day) { return Text("Tomorrow") }
            if calendar.isDateInYesterday(day) { return Text("Yesterday") }
            let format = Date.FormatStyle.dateTime.weekday(.wide).month(.abbreviated).day()
            return Text(day, format: calendar.component(.year, from: day) == calendar.component(.year, from: Date())
                        ? format : format.year())
        }

        private func releaseGrid(
            _ releases: [UpcomingRelease], columns: [GridItem], metrics: PlozzMetrics, width: CGFloat
        ) -> some View {
            LazyVGrid(columns: columns, alignment: .leading, spacing: metrics.gridSpacing) {
                ForEach(releases) { release in
                    UpcomingReleaseCard(release: release)
                        .environment(\.plozzMetrics, metrics)
                        .frame(width: width)
                        .contextMenu { Button("Hide title") { model.hide(release) } }
                        .navigationEntryFocus(Calendar.current.startOfDay(for: release.date) >= selectedDay ? .content : nil)
                }
            }
        }
    }

    public struct UpcomingHomeRow: View {
        public let title: Text
        public let releases: [UpcomingRelease]
        public let onSeeAll: (() -> Void)?
        private let onFocusEntered: (() -> Void)?
        private let onFocusChange: ((MediaItem?) -> Void)?
        private let onCardFocused: ((MediaItem) -> Void)?
        @Environment(\.mediaItemNavigator) private var navigate
        private let isShowcase: Bool
        private let layout: CollectionSection.CardStyle?
        private let spoilers: SpoilerSettings
        private var posterStyle: PosterCardView.Style { layout == .landscape ? .landscape : .poster }
        @State private var focusedRelease: UpcomingRelease.ID?


        public init(
            title: Text = Text("Upcoming"),
            releases: [UpcomingRelease],
            layout: CollectionSection.CardStyle? = nil, spoilers: SpoilerSettings = .default,
            isShowcase: Bool = false,
            onFocusEntered: (() -> Void)? = nil,
            onFocusChange: ((MediaItem?) -> Void)? = nil,
            onCardFocused: ((MediaItem) -> Void)? = nil,
            onSeeAll: (() -> Void)?
        ) {
            self.title = title
            self.releases = releases
            self.layout = layout
            self.spoilers = spoilers
            self.isShowcase = isShowcase
            self.onSeeAll = onSeeAll
            self.onFocusEntered = onFocusEntered
            self.onFocusChange = onFocusChange
            self.onCardFocused = onCardFocused
        }

        public var body: some View {
            rail
                .environment(\.plozzShowsProgressBars, false)
                .environment(\.plozzShowsUnwatchedEpisodeCount, false)
                .environment(\.plozzWatchStatusIndicator, .hidden)
        }

        @ViewBuilder private var rail: some View {
            if layout == nil || (layout == .featured && !isShowcase) {
                FeaturedMediaRowPresentation(title: title, releaseCards: layout == nil, onBrowse: onSeeAll) { size in
                    ForEach(releases) { release in
                        let control = FeaturedCardControl(
                            item: release.item, size: size, spoilers: spoilers, subtitle: SeriesUpcoming.releaseLine(for: release),
                            release: layout == nil ? release : nil,
                            onFocus: { reportFocus($0, release: release) },
                            onSelect: { navigate?(release.item) }
                        ) { EmptyView() }
                        control
                    }
                    if let onSeeAll {
                        MediaRowBrowseCard(width: size.width, featuredSize: size, onFocus: { onFocusEntered?() }, action: onSeeAll)
                    }
                }
                .task(id: focusedRelease) {
                    guard let focusedRelease, let onFocusChange else { return }
                    do { try await Task.sleep(for: .milliseconds(80)) } catch { return }
                    onFocusChange(releases.first { $0.id == focusedRelease }?.item)
                }
            } else {
                standardRail
            }
        }

        private func reportFocus(_ focused: Bool, release: UpcomingRelease) {
            guard isShowcase else { return }
            if focused {
                onCardFocused?(release.item)
                onFocusEntered?()
                focusedRelease = release.id
            } else if focusedRelease == release.id {
                focusedRelease = nil
            }
        }

        @ViewBuilder private var standardRail: some View {
                MediaRowView(
                    title: title, items: releases.map(\.item), style: posterStyle, spoilerSettings: spoilers,
                    leadingInset: 0, onFocusEntered: onFocusEntered,
                    onFocusChange: onFocusChange, onCardFocused: onCardFocused,
                    onSelect: { navigate?($0) }
                )
                .cardSubtitles { item in
                    releases.first { $0.item.stablePresentationID == item.stablePresentationID }
                        .map { SeriesUpcoming.releaseLine(for: $0) }
                }
                .browsingRow(onSeeAll)
                .transformEnvironment(\.plozzCardCaptionsHidden) { if isShowcase { $0 = true } }
        }
    }

    private extension UpcomingRelease {
        var compactCaption: CompactCardSubtitle {
            let day = Date.FormatStyle.dateTime.month(.abbreviated).day()
            let format = Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year) ? day : day.year()
            let dateFormat = datePrecision == .dateAndTime ? format.hour().minute() : format
            let context: LocalizedStringResource
            if kind == .digital {
                context = "Digital"
            } else if episodes.count > 1 {
                context = "\(episodes.count) episodes"
            } else if episodes.first?.episodeNumber == 1, let season = episodes.first?.seasonNumber, season > 1 {
                context = "Season \(season)"
            } else {
                context = posterSubtitle ?? "New episode"
            }
            return CompactCardSubtitle(
                short: Text(SeriesUpcoming.releaseDetail(context, date: date, format: dateFormat)),
                minimum: Text(date, format: dateFormat)
            )
        }
    }

    private struct UpcomingReleaseCard: View {
        let release: UpcomingRelease
        var focusRequest: UUID?
        var onFocusRequestHandled: ((UUID) -> Void)?
        @Environment(\.mediaItemNavigator) private var navigate

        private var spokenSubtitle: LocalizedStringResource {
            let date = release.date
            let format = Date.FormatStyle.dateTime.month(.abbreviated).day().year()
            let dateFormat = release.datePrecision == .dateAndTime ? format.hour().minute() : format
            if let subtitle = release.subtitle {
                return SeriesUpcoming.releaseDetail(subtitle, date: date, format: dateFormat)
            }
            return "Digital release \(date, format: dateFormat)"
        }

        var body: some View {
            card
        }

        private var card: some View {
            PosterCardView(
                item: release.item, style: .poster, captionSubtitle: release.posterSubtitle,
                accessibilitySubtitle: spokenSubtitle,
                focusRequest: focusRequest,
                onFocusRequestHandled: {
                    if let focusRequest { onFocusRequestHandled?(focusRequest) }
                }
            ) { navigate?(release.item) }
            .environment(\.plozzShowsProgressBars, false)
            .environment(\.plozzShowsUnwatchedEpisodeCount, false)
            .environment(\.plozzWatchStatusIndicator, .hidden)
        }
    }

    struct UpcomingCalendar: View {
        @Binding var selectedDay: Date
        let interval: DateInterval
        var dismissesOnSelection = true
        @Environment(\.dismiss) private var dismiss
        @Environment(\.themePalette) private var palette
        @State private var month: Date = Date()

        var body: some View {
                let calendar = Calendar.current
                let start = calendar.dateInterval(of: .month, for: month)!.start
                let dayCount = calendar.range(of: .day, in: .month, for: month)!.count
                let offset = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
                VStack(spacing: 24) {
                    HStack {
                        calendarControl(
                            Button("Previous month", systemImage: "chevron.left") {
                                month = calendar.date(byAdding: .month, value: -1, to: month)!
                            }
                            .labelStyle(.iconOnly)
                            .accessibilityIdentifier("upcoming.calendar.previous")
                            .disabled(start <= interval.start)
                        )
                        Text(month, format: .dateTime.month(.wide).year())
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .frame(maxWidth: .infinity)
                            .layoutPriority(1)
                            .accessibilityIdentifier("upcoming.calendar.month")
                        calendarControl(
                            Button("Next month", systemImage: "chevron.right") {
                                month = calendar.date(byAdding: .month, value: 1, to: month)!
                            }
                            .labelStyle(.iconOnly)
                            .accessibilityIdentifier("upcoming.calendar.next")
                            .disabled(calendar.date(byAdding: .month, value: 1, to: start)! >= interval.end)
                        )
                    }
                    Grid(horizontalSpacing: 16, verticalSpacing: 16) {
                        GridRow {
                            ForEach(0..<7, id: \.self) { index in
                                Text(
                                    verbatim: calendar.shortStandaloneWeekdaySymbols[
                                        (calendar.firstWeekday - 1 + index) % 7]
                                )
                                .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        ForEach(0..<((offset + dayCount + 6) / 7), id: \.self) { week in
                            GridRow {
                                ForEach(0..<7, id: \.self) { weekday in
                                    let index = week * 7 + weekday - offset
                                    if index >= 0, index < dayCount {
                                        calendarCell(calendar.date(byAdding: .day, value: index, to: start)!)
                                    } else {
                                        Color.clear.frame(width: 104, height: 66)
                                    }
                                }
                            }
                        }
                    }
                    Button("Cancel") { dismiss() }
                }
                .plozzActionButton(role: .secondary)
                .frame(width: 7 * 104 + 6 * 16)
                .padding(48)
                .onAppear { month = selectedDay }
        }

        private func calendarCell(_ day: Date) -> some View {
            let calendar = Calendar.current
            return calendarControl(dayButton(day))
                .modifier(UpcomingDateSelectionBackground(
                    isSelected: calendar.isDate(day, inSameDayAs: selectedDay)
                ))
                .disabled(day < interval.start || day >= interval.end)
                .accessibilityAddTraits(calendar.isDate(day, inSameDayAs: selectedDay) ? .isSelected : [])
                .accessibilityLabel(Text(day, format: .dateTime.weekday().month().day()))
                .accessibilityValue(calendar.isDateInToday(day) ? Text("Today") : Text(verbatim: ""))
                .accessibilityIdentifier("upcoming.calendar.day.\(calendar.component(.day, from: day))")
        }

        @ViewBuilder
        private func calendarControl(_ control: some View) -> some View {
            if #available(tvOS 26.0, *) {
                control
                    .buttonSizing(.flexible)
                    .frame(width: 104, height: 66)
            } else {
                control.frame(width: 104, height: 66)
            }
        }

        private func dayButton(_ day: Date) -> some View {
            let isToday = Calendar.current.isDateInToday(day)
            return Button {
                selectedDay = day
                dismiss()
            } label: {
                Text(day, format: .dateTime.day())
                    .font(.body)
                    .fontWeight(isToday ? .bold : .regular)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: 40, height: 32)
                    .overlay(alignment: .bottom) {
                        if isToday {
                            Circle().fill()
                                .frame(width: 5, height: 5)
                                .offset(y: 7)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
            }
            .buttonBorderShape(.roundedRectangle(radius: 16))
            .plozzActionButton(role: .secondary)
            .tint(palette.primaryText)
        }
    }
#endif
