// MARK: - Coordinator Protocol
protocol Coordinator: AnyObject {
    var navigationController: UINavigationController { get set }
    var childCoordinators: [Coordinator] { get set }
    var rootViewController: UIViewController? { get }
    
    func start()
    func finish()
}

extension Coordinator {
    func finish() {
        childCoordinators.removeAll()
    }
}

// MARK: - Auth Service
class AuthService {
    static let shared = AuthService()
    private let defaults = UserDefaults.standard
    
    private let isAuthorizedKey = "isAuthorized"
    private let hasSeenOnboardingKey = "hasSeenOnboarding"
    
    var isAuthorized: Bool {
        get { defaults.bool(forKey: isAuthorizedKey) }
        set { defaults.set(newValue, forKey: isAuthorizedKey) }
    }
    
    var hasSeenOnboarding: Bool {
        get { defaults.bool(forKey: hasSeenOnboardingKey) }
        set { defaults.set(newValue, forKey: hasSeenOnboardingKey) }
    }
    
    func logout() {
        isAuthorized = false
        hasSeenOnboarding = false
    }
}

// MARK: - App Coordinator
class AppCoordinator: Coordinator {
    var navigationController: UINavigationController
    var childCoordinators: [Coordinator] = []
    var rootViewController: UIViewController? {
        return navigationController
    }
    
    private let window: UIWindow
    
    init(window: UIWindow) {
        self.window = window
        self.navigationController = UINavigationController()
        self.navigationController.isNavigationBarHidden = true
    }
    
    func start() {
        window.rootViewController = navigationController
        window.makeKeyAndVisible()
        
        checkAuthStatus()
    }
    
    private func checkAuthStatus() {
        let authService = AuthService.shared
        
        if authService.isAuthorized && authService.hasSeenOnboarding {
            showMainFlow()
        } else {
            showAuthFlow()
        }
    }
    
    func showAuthFlow() {
        childCoordinators.removeAll()
        let authCoordinator = AuthCoordinator(navigationController: navigationController)
        authCoordinator.parentCoordinator = self
        childCoordinators.append(authCoordinator)
        authCoordinator.start()
    }
    
    func showMainFlow() {
        childCoordinators.removeAll()
        let mainCoordinator = MainCoordinator(navigationController: navigationController)
        mainCoordinator.parentCoordinator = self
        childCoordinators.append(mainCoordinator)
        mainCoordinator.start()
    }
    
    func restart() {
        childCoordinators.removeAll()
        checkAuthStatus()
    }
}

// MARK: - Auth Coordinator
class AuthCoordinator: Coordinator {
    var navigationController: UINavigationController
    var childCoordinators: [Coordinator] = []
    var rootViewController: UIViewController?
    weak var parentCoordinator: AppCoordinator?
    
    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }
    
    func start() {
        showPhoneScreen()
    }
    
    func showPhoneScreen() {
        let phoneView = PhoneInputView(coordinator: self)
        let hostingController = UIHostingController(rootView: phoneView)
        rootViewController = hostingController
        navigationController.setViewControllers([hostingController], animated: false)
    }
    
    func showCodeScreen(phone: String) {
        let codeView = CodeInputView(phone: phone, coordinator: self)
        let hostingController = UIHostingController(rootView: codeView)
        navigationController.pushViewController(hostingController, animated: true)
    }
    
    func authenticationCompleted() {
        AuthService.shared.isAuthorized = true
        
        if AuthService.shared.hasSeenOnboarding {
            parentCoordinator?.showMainFlow()
        } else {
            showOnboarding()
        }
    }
    
    func showOnboarding() {
        let onboardingCoordinator = OnboardingCoordinator(navigationController: navigationController)
        onboardingCoordinator.parentCoordinator = self
        childCoordinators.append(onboardingCoordinator)
        onboardingCoordinator.start()
    }
    
    func onboardingCompleted() {
        AuthService.shared.hasSeenOnboarding = true
        parentCoordinator?.showMainFlow()
    }
}

// MARK: - Onboarding Coordinator
class OnboardingCoordinator: Coordinator {
    var navigationController: UINavigationController
    var childCoordinators: [Coordinator] = []
    var rootViewController: UIViewController?
    weak var parentCoordinator: AuthCoordinator?
    
    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }
    
    func start() {
        let onboardingView = OnboardingView(coordinator: self)
        let hostingController = UIHostingController(rootView: onboardingView)
        rootViewController = hostingController
        navigationController.pushViewController(hostingController, animated: true)
    }
    
    func finish() {
        parentCoordinator?.onboardingCompleted()
    }
}

// MARK: - Main Coordinator (TabBar)
class MainCoordinator: Coordinator {
    var navigationController: UINavigationController
    var childCoordinators: [Coordinator] = []
    var rootViewController: UIViewController? {
        return tabBarController
    }
    weak var parentCoordinator: AppCoordinator?
    
    private var tabBarController: UITabBarController?
    
    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }
    
    func start() {
        let tabBarController = UITabBarController()
        
        // Map Tab
        let mapNav = UINavigationController()
        mapNav.isNavigationBarHidden = true
        let mapCoordinator = MapCoordinator(navigationController: mapNav)
        childCoordinators.append(mapCoordinator)
        mapCoordinator.start()
        mapNav.tabBarItem = UITabBarItem(title: "Карта", image: UIImage(systemName: "map"), tag: 0)
        
        // Settings Tab
        let settingsNav = UINavigationController()
        settingsNav.isNavigationBarHidden = true
        let settingsCoordinator = SettingsCoordinator(navigationController: settingsNav)
        settingsCoordinator.parentCoordinator = self
        childCoordinators.append(settingsCoordinator)
        settingsCoordinator.start()
        settingsNav.tabBarItem = UITabBarItem(title: "Настройки", image: UIImage(systemName: "gearshape"), tag: 1)
        
        tabBarController.viewControllers = [mapNav, settingsNav]
        
        self.tabBarController = tabBarController
        navigationController.setViewControllers([tabBarController], animated: true)
    }
    
    func logout() {
        parentCoordinator?.restart()
    }
}

// MARK: - Map Coordinator
class MapCoordinator: Coordinator {
    var navigationController: UINavigationController
    var childCoordinators: [Coordinator] = []
    var rootViewController: UIViewController?
    
    private weak var presentedModalController: UIViewController?
    
    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }
    
    func start() {
        let mapView = MapView(coordinator: self)
        let hostingController = UIHostingController(rootView: mapView)
        rootViewController = hostingController
        navigationController.setViewControllers([hostingController], animated: false)
    }
    
    func showModalScreen(type: ModalType) {
        // Если уже есть открытая модалка, сначала закрываем её
        guard presentedModalController == nil else {
            print("⚠️ Modal already presented")
            return
        }
        
        let modalView = ModalView(type: type, coordinator: self)
        let hostingController = UIHostingController(rootView: modalView)
        hostingController.modalPresentationStyle = .pageSheet
        
        if let sheet = hostingController.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        
        presentedModalController = hostingController
        
        navigationController.present(hostingController, animated: true)
    }
    
    func dismissModal() {
        guard presentedModalController != nil else {
            print("⚠️ No modal to dismiss")
            return
        }
        
        navigationController.dismiss(animated: true) { [weak self] in
            self?.presentedModalController = nil
        }
    }
}

// MARK: - Settings Coordinator
class SettingsCoordinator: Coordinator {
    var navigationController: UINavigationController
    var childCoordinators: [Coordinator] = []
    var rootViewController: UIViewController?
    weak var parentCoordinator: MainCoordinator?
    
    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }
    
    func start() {
        let settingsView = SettingsView(coordinator: self)
        let hostingController = UIHostingController(rootView: settingsView)
        rootViewController = hostingController
        navigationController.setViewControllers([hostingController], animated: false)
    }
    
    func logout() {
        AuthService.shared.logout()
        parentCoordinator?.logout()
    }
}

// MARK: - SwiftUI Views

import SwiftUI
import MapKit

// Phone Input View
struct PhoneInputView: View {
    weak var coordinator: AuthCoordinator?
    @State private var phone: String = ""
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            Text("Вход")
                .font(.largeTitle)
                .bold()
            
            Text("Введите номер телефона")
                .foregroundColor(.gray)
            
            TextField("Номер телефона", text: $phone)
                .keyboardType(.phonePad)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 40)
            
            Button(action: {
                coordinator?.showCodeScreen(phone: phone)
            }) {
                Text("Продолжить")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
            .padding(.horizontal, 40)
            .disabled(phone.isEmpty)
            
            Spacer()
        }
    }
}

// Code Input View
struct CodeInputView: View {
    let phone: String
    weak var coordinator: AuthCoordinator?
    @State private var code: String = ""
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            Text("Подтверждение")
                .font(.largeTitle)
                .bold()
            
            Text("Код отправлен на \(phone)")
                .foregroundColor(.gray)
            
            TextField("Код", text: $code)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 40)
            
            Button(action: {
                coordinator?.authenticationCompleted()
            }) {
                Text("Войти")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
            .padding(.horizontal, 40)
            .disabled(code.isEmpty)
            
            Spacer()
        }
    }
}

// Onboarding View
struct OnboardingView: View {
    weak var coordinator: OnboardingCoordinator?
    @State private var currentPage = 0
    
    let pages = [
        OnboardingPage(title: "Добро пожаловать", description: "Это первый экран онбординга", icon: "hand.wave.fill"),
        OnboardingPage(title: "Удобная навигация", description: "Это второй экран онбординга", icon: "map.fill"),
        OnboardingPage(title: "Начнем!", description: "Это третий экран онбординга", icon: "checkmark.circle.fill")
    ]
    
    var body: some View {
        VStack {
            TabView(selection: $currentPage) {
                ForEach(0..<pages.count, id: \.self) { index in
                    OnboardingPageView(page: pages[index])
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            
            Button(action: {
                coordinator?.finish()
            }) {
                Text(currentPage == pages.count - 1 ? "Начать" : "Пропустить")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 30)
        }
    }
}

struct OnboardingPage {
    let title: String
    let description: String
    let icon: String
}

struct OnboardingPageView: View {
    let page: OnboardingPage
    
    var body: some View {
        VStack(spacing: 30) {
            Image(systemName: page.icon)
                .font(.system(size: 100))
                .foregroundColor(.blue)
            
            Text(page.title)
                .font(.title)
                .bold()
            
            Text(page.description)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
    }
}

// Map View
struct MapView: View {
    weak var coordinator: MapCoordinator?
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 55.7558, longitude: 37.6173),
        span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
    )
    
    var body: some View {
        ZStack {
            Map(coordinateRegion: $region)
                .edgesIgnoringSafeArea(.all)
            
            VStack {
                Spacer()
                
                HStack {
                    Spacer()
                    
                    VStack(spacing: 15) {
                        ForEach(ModalType.allCases, id: \.self) { type in
                            Button(action: {
                                coordinator?.showModalScreen(type: type)
                            }) {
                                Image(systemName: type.icon)
                                    .font(.title2)
                                    .foregroundColor(.white)
                                    .frame(width: 56, height: 56)
                                    .background(Color.blue)
                                    .clipShape(Circle())
                                    .shadow(radius: 4)
                            }
                        }
                    }
                    .padding(.trailing, 20)
                    .padding(.bottom, 100)
                }
            }
        }
    }
}

enum ModalType: CaseIterable {
    case profile
    case settings
    case info
    
    var title: String {
        switch self {
        case .profile: return "Профиль"
        case .settings: return "Настройки карты"
        case .info: return "Информация"
        }
    }
    
    var icon: String {
        switch self {
        case .profile: return "person.circle.fill"
        case .settings: return "slider.horizontal.3"
        case .info: return "info.circle.fill"
        }
    }
}

// Modal View
struct ModalView: View {
    let type: ModalType
    weak var coordinator: MapCoordinator?
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Image(systemName: type.icon)
                    .font(.system(size: 60))
                    .foregroundColor(.blue)
                    .padding(.top, 40)
                
                Text(type.title)
                    .font(.title)
                    .bold()
                
                Text("Это модальный экран типа \(type.title)")
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                
                Spacer()
            }
            .navigationTitle(type.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Закрыть") {
                        coordinator?.dismissModal()
                    }
                }
            }
        }
    }
}

// Settings View
struct SettingsView: View {
    weak var coordinator: SettingsCoordinator?
    
    let settings = [
        SettingItem(title: "Профиль", icon: "person.fill"),
        SettingItem(title: "Уведомления", icon: "bell.fill"),
        SettingItem(title: "Конфиденциальность", icon: "lock.fill"),
        SettingItem(title: "Язык", icon: "globe"),
        SettingItem(title: "Тема", icon: "paintbrush.fill"),
        SettingItem(title: "О приложении", icon: "info.circle.fill")
    ]
    
    var body: some View {
        NavigationView {
            List {
                Section {
                    ForEach(settings, id: \.title) { setting in
                        HStack {
                            Image(systemName: setting.icon)
                                .foregroundColor(.blue)
                                .frame(width: 30)
                            
                            Text(setting.title)
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                                .font(.caption)
                        }
                        .padding(.vertical, 8)
                    }
                }
                
                Section {
                    Button(action: {
                        coordinator?.logout()
                    }) {
                        HStack {
                            Image(systemName: "arrow.right.square.fill")
                                .foregroundColor(.red)
                                .frame(width: 30)
                            
                            Text("Выйти")
                                .foregroundColor(.red)
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            .navigationTitle("Настройки")
        }
    }
}

struct SettingItem {
    let title: String
    let icon: String
}

// MARK: - App Entry Point
import UIKit

// MARK: - AppDelegate
@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        return true
    }
    
    // MARK: UISceneSession Lifecycle
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
    
    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
    }
}

// MARK: - SceneDelegate
class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    
    var window: UIWindow?
    var appCoordinator: AppCoordinator?
    
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }
        
        let window = UIWindow(windowScene: windowScene)
        self.window = window
        
        appCoordinator = AppCoordinator(window: window)
        appCoordinator?.start()
    }
    
    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
    }
    
    func sceneDidBecomeActive(_ scene: UIScene) {
        // Called when the scene has moved from an inactive state to an active state.
    }
    
    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
    }
    
    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called as the scene transitions from the background to the foreground.
    }
    
    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
    }
}
