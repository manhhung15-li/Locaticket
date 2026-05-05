import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/set_password_screen.dart';
import 'features/auth/screens/reset_password_screen.dart';
import 'features/auth/screens/accept_invitation_screen.dart';
import 'features/auth/screens/change_password_screen.dart';
import 'features/main/screens/main_screen.dart';
import 'package:app_links/app_links.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');

  final supabaseUrl = dotenv.env['SUPABASE_URL'];
  final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'];

  if (supabaseUrl == null || supabaseAnonKey == null) {
    throw Exception('SUPABASE_URL and SUPABASE_ANON_KEY must be set in .env');
  }

  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final StreamSubscription<AuthState> _authSubscription;
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _setupAuthListener();
    _initDeepLink();
  }

  void _initDeepLink() {
    _appLinks = AppLinks();
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });
  }

  void _handleDeepLink(Uri uri) {
    print('🔗 Link nhận được: $uri');
    // Kiểm tra link: locaticket://accept-invitation?token=...
    // Hoặc: locaticket://reset-password?token=...

    if (uri.scheme == 'locaticket') {
      // Xử lý accept-invitation
      if (uri.host == 'accept-invitation') {
        final token = uri.pathSegments.isNotEmpty
            ? uri.pathSegments.last
            : null;
        if (token != null && token.isNotEmpty) {
          print('✅ Bắt được Token từ Path: $token');
          _navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => AcceptInvitationScreen(token: token),
            ),
          );
        } else {
          print('❌ Link không chứa Token');
        }
      }

      // Xử lý reset-password
      if (uri.host == 'reset-password') {
        final token = uri.queryParameters['token'];
        if (token != null && token.isNotEmpty) {
          print('✅ Bắt được Token reset password: $token');
          _navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => ResetPasswordScreen(token: token),
            ),
          );
        } else {
          print('❌ Link reset-password không chứa Token');
        }
      }
    }
  }

  void _setupAuthListener() {
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      data,
    ) {
      final AuthChangeEvent event = data.event;

      // Khi user click link reset password từ email
      if (event == AuthChangeEvent.passwordRecovery) {
        print('🔐 Password recovery event triggered');
        // Dùng navigatorKey để đưa người dùng sang màn hình đặt mật khẩu
        _navigatorKey.currentState?.pushNamed('/reset-password');
      }

      // Khi user được mời (accept invitation)
      if (event == AuthChangeEvent.userUpdated) {
        print('✅ User updated event');
      }
    });
  }

  @override
  void dispose() {
    _authSubscription
        .cancel(); //  hủy lắng nghe khi thoát app để tránh tràn bộ nhớ
    _linkSubscription?.cancel(); // Hủy lắng nghe deep link khi thoát app
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey, // Gắn chìa khóa vào MaterialApp
      title: 'LocaTicket',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        useMaterial3: true,
      ),
      // Khai báo các tuyến đường (routes) để dùng được pushNamed
      routes: {
        '/login': (context) => const LoginScreen(),
        '/set-password': (context) => const SetPasswordScreen(),
        '/reset-password': (context) => const ResetPasswordScreen(),
        '/change-password': (context) => const ChangePasswordScreen(),
        '/home': (context) => const MainScreen(),
      },
      // Xử lý các route có tham số (như accept-invitation?token=xxx)
      onGenerateRoute: (settings) {
        if (settings.name?.startsWith('/accept-invitation') ?? false) {
          final uri = Uri.parse(settings.name!);
          final token = uri.queryParameters['token'];
          if (token != null) {
            return MaterialPageRoute(
              builder: (context) => AcceptInvitationScreen(token: token),
            );
          }
        }
        return null;
      },
      initialRoute: '/login', // App mở lên mặc định vào '/' (LoginScreen)
    );
  }
}
