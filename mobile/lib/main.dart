import 'package:material_ui/material_ui.dart';
import 'data/attenix_repository.dart';
import 'models/attenix_models.dart';
import 'screens/admin_shell.dart';
import 'screens/faculty_shell.dart';
import 'screens/sign_in_screen.dart';
import 'screens/student_shell.dart';
import 'theme/attenix_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AttenixApp());
}

class AttenixApp extends StatefulWidget {
  const AttenixApp({super.key});

  @override
  State<AttenixApp> createState() => _AttenixAppState();
}

class _AttenixAppState extends State<AttenixApp> {
  final AttenixController _controller = AttenixController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) => MaterialApp(
        title: 'ATTENIX',
        debugShowCheckedModeBanner: false,
        theme: AttenixTheme.light(),
        darkTheme: AttenixTheme.dark(),
        themeMode: _controller.themeMode,
        home: _buildHome(),
      ),
    );
  }

  Widget _buildHome() {
    if (!_controller.isSignedIn) {
      return SignInScreen(controller: _controller);
    }
    switch (_controller.activeRole) {
      case UserRole.student:
        return StudentShell(controller: _controller);
      case UserRole.faculty:
        return FacultyShell(controller: _controller);
      case UserRole.departmentCoordinator:
      case UserRole.departmentAdmin:
      case UserRole.principal:
      case UserRole.superAdmin:
        return AdminShell(controller: _controller);
    }
  }
}
