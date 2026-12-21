import SwiftUI
import WebKit

@main
struct ClassicFirefoxApp: App {
    var body: some Scene {
        WindowGroup {
            ClassicBrowserView()
        }
    }
}

struct BrowserTab: Identifiable {
    let id = UUID()
    var title: String = "Mozilla Firefox Start Page"
    var urlString: String = "about:home"
    var isHome: Bool = true
    var canGoBack: Bool = false
    var canGoForward: Bool = false
    var isLoading: Bool = false
    var progress: Double = 0.0
    let webView: WKWebView

    init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        self.webView = WKWebView(frame: .zero, configuration: config)
        self.webView.allowsBackForwardNavigationGestures = true
    }
}

class BrowserManager: ObservableObject {
    @Published var tabs: [BrowserTab] = [BrowserTab()]
    @Published var selectedTabIndex: Int = 0
    @Published var addressBarText: String = ""

    var currentTab: BrowserTab {
        get { tabs[selectedTabIndex] }
        set { tabs[selectedTabIndex] = newValue }
    }

    func addTab() {
        tabs.append(BrowserTab())
        selectedTabIndex = tabs.count - 1
        addressBarText = ""
    }

    func closeTab(at index: Int) {
        if tabs.count == 1 {
            tabs[0] = BrowserTab()
            addressBarText = ""
            return
        }
        tabs.remove(at: index)
        if selectedTabIndex >= tabs.count {
            selectedTabIndex = tabs.count - 1
        }
        syncAddressBar()
    }

    func selectTab(at index: Int) {
        selectedTabIndex = index
        syncAddressBar()
    }

    func syncAddressBar() {
        addressBarText = currentTab.isHome ? "" : currentTab.urlString
    }

    func navigate(input rawInput: String) {
        var input = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }

        if input.lowercased() == "about:home" {
            tabs[selectedTabIndex].isHome = true
            tabs[selectedTabIndex].title = "Mozilla Firefox Start Page"
            tabs[selectedTabIndex].urlString = "about:home"
            addressBarText = ""
            return
        }

        if !input.contains(".") || input.contains(" ") {
            let query = input.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            input = "https://google.com"
        } else if !input.hasPrefix("http://") && !input.hasPrefix("https://") {
            input = "https://\(input)"
        }

        if let url = URL(string: input) {
            tabs[selectedTabIndex].isHome = false
            tabs[selectedTabIndex].urlString = input
            addressBarText = input
            tabs[selectedTabIndex].webView.load(URLRequest(url: url))
        }
    }
}
struct WebViewWrapper: UIViewRepresentable {
    @ObservedObject var manager: BrowserManager
    let tabIndex: Int

    func makeUIView(context: Context) -> WKWebView {
        let webView = manager.tabs[tabIndex].webView
        webView.navigationDelegate = context.coordinator
        webView.addObserver(context.coordinator, forKeyPath: #keyPath(WKWebView.estimatedProgress), options: .new, context: nil)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(manager: manager, tabIndex: tabIndex)
    }

    class Coordinator: NSObject, WKNavigationDelegate {
        var manager: BrowserManager
        var tabIndex: Int

        init(manager: BrowserManager, tabIndex: Int) {
            self.manager = manager
            self.tabIndex = tabIndex
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard tabIndex < manager.tabs.count else { return }
            manager.tabs[tabIndex].isLoading = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard tabIndex < manager.tabs.count else { return }
            manager.tabs[tabIndex].isLoading = false
            manager.tabs[tabIndex].canGoBack = webView.canGoBack
            manager.tabs[tabIndex].canGoForward = webView.canGoForward
            if let title = webView.title, !title.isEmpty {
                manager.tabs[tabIndex].title = title
            }
            if let current = webView.url?.absoluteString {
                manager.tabs[tabIndex].urlString = current
                if manager.selectedTabIndex == tabIndex {
                    manager.addressBarText = current
                }
            }
        }

        override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey : Any]?, context: UnsafeMutableRawPointer?) {
            if keyPath == "estimatedProgress" {
                DispatchQueue.main.async {
                    guard self.tabIndex < self.manager.tabs.count else { return }
                    self.manager.tabs[self.tabIndex].progress = self.manager.tabs[self.tabIndex].webView.estimatedProgress
                }
            }
        }
    }
}
struct ClassicBrowserView: View {
    @StateObject private var manager = BrowserManager()
    @State private var homeSearchText: String = ""

    private func loadBundleImage(_ name: String) -> UIImage? {
        if let path = Bundle.main.path(forResource: name, ofType: "png") {
            return UIImage(contentsOfFile: path)
        }
        return UIImage(named: name)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Button(action: { manager.currentTab.webView.goBack() }) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(manager.currentTab.canGoBack ? .white : .white.opacity(0.4))
                            .frame(width: 32, height: 32)
                            .background(
                                Circle()
                                    .fill(LinearGradient(colors: [Color(red: 0.25, green: 0.55, blue: 0.85), Color(red: 0.12, green: 0.35, blue: 0.65)], startPoint: .top, endPoint: .bottom))
                            )
                            .overlay(Circle().stroke(Color.black.opacity(0.4), lineWidth: 1))
                    }
                    .disabled(!manager.currentTab.canGoBack)

                    Button(action: { manager.currentTab.webView.goForward() }) {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(manager.currentTab.canGoForward ? .black : .gray)
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(Color(white: 0.92)))
                            .overlay(Circle().stroke(Color.gray, lineWidth: 1))
                    }
                    .disabled(!manager.currentTab.canGoForward)

                    Button(action: {
                        if manager.currentTab.isLoading {
                            manager.currentTab.webView.stopLoading()
                        } else {
                            manager.currentTab.webView.reload()
                        }
                    }) {
                        Image(systemName: manager.currentTab.isLoading ? "xmark" : "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.black)
                            .frame(width: 26, height: 26)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.92)))
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.gray, lineWidth: 1))
                    }

                    Button(action: { manager.navigate(input: "about:home") }) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 13))
                            .foregroundColor(.black)
                            .frame(width: 26, height: 26)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.92)))
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.gray, lineWidth: 1))
                    }

                    HStack(spacing: 6) {
                        if let logo = loadBundleImage("Logo") {
                            Image(uiImage: logo)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 18, height: 18)
                        } else {
                            Image(systemName: "globe")
                                .foregroundColor(.orange)
                        }

                        TextField("Search Google or enter address", text: $manager.addressBarText, onCommit: {
                            manager.navigate(input: manager.addressBarText)
                        })
                        .font(.system(size: 13))
                        .foregroundColor(.black)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .keyboardType(.URL)

                        if !manager.addressBarText.isEmpty {
                            Button(action: { manager.addressBarText = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.white)
                    .cornerRadius(4)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color(red: 0.45, green: 0.55, blue: 0.68), lineWidth: 1.2)
                    )
                }
                .padding(.horizontal, 8)
                .padding(.top, 6)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(Array(manager.tabs.enumerated()), id: \.element.id) { index, tab in
                            let isSelected = (index == manager.selectedTabIndex)

                            HStack(spacing: 6) {
                                if let logo = loadBundleImage("Logo") {
                                    Image(uiImage: logo)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 14, height: 14)
                                }

                                Text(tab.title)
                                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                                    .foregroundColor(.black)
                                    .lineLimit(1)
                                    .frame(maxWidth: 120, alignment: .leading)

                                Button(action: { manager.closeTab(at: index) }) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(.gray)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Group {
                                    if let tabImg = loadBundleImage("Tab") {
                                        Image(uiImage: tabImg)
                                            .resizable(capInsets: EdgeInsets(top: 6, leading: 10, bottom: 2, trailing: 10), resizingMode: .stretch)
                                            .opacity(isSelected ? 1.0 : 0.65)
                                    } else {
                                        RoundedRectangle(cornerRadius: 5)
                                            .fill(isSelected ? Color.white : Color(white: 0.82))
                                    }
                                }
                            )
                            .onTapGesture {
                                manager.selectTab(at: index)
                            }
                        }

                        Button(action: { manager.addTab() }) {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.black)
                                .frame(width: 24, height: 24)
                                .background(Color(white: 0.88))
                                .cornerRadius(4)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.gray.opacity(0.6), lineWidth: 1))
                        }
                        .padding(.leading, 4)
                    }
                    .padding(.horizontal, 8)
                }
            }
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.82, green: 0.88, blue: 0.95),
                        Color(red: 0.68, green: 0.77, blue: 0.88)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            if manager.currentTab.isLoading {
                ProgressView(value: manager.currentTab.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color(red: 0.9, green: 0.45, blue: 0.1)))
            } else {
                Divider().background(Color.gray)
            }

            ZStack {
                ForEach(Array(manager.tabs.enumerated()), id: \.element.id) { index, tab in
                    if index == manager.selectedTabIndex {
                        if tab.isHome {
                            VStack(spacing: 20) {
                                Spacer()

                                if let logo = loadBundleImage("Logo") {
                                    Image(uiImage: logo)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 110, height: 110)
                                }

                                Text("Mozilla Firefox")
                                    .font(.system(size: 26, weight: .bold, design: .serif))
                                    .foregroundColor(Color(red: 0.2, green: 0.2, blue: 0.25))

                                HStack {
                                    TextField("Google Search", text: $homeSearchText, onCommit: {
                                        manager.navigate(input: homeSearchText)
                                        homeSearchText = ""
                                    })
                                    .textFieldStyle(RoundedBorderTextFieldStyle())
                                    .frame(maxWidth: 340)

                                    Button("Search") {
                                        manager.navigate(input: homeSearchText)
                                        homeSearchText = ""
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color(white: 0.9))
                                    .foregroundColor(.black)
                                    .cornerRadius(4)
                                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.gray, lineWidth: 1))
                                }
                                .padding(.horizontal)

                                Spacer()
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color(red: 0.96, green: 0.96, blue: 0.97))
                        } else {
                            WebViewWrapper(manager: manager, tabIndex: index)
                                .edgesIgnoringSafeArea(.bottom)
                        }
                    }
                }
            }
        }
    }
}
