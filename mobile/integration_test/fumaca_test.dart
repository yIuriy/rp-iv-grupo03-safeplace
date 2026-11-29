// Suíte de fumaça (#326) no aparelho: `flutter test integration_test -d <emulador>`. Os cenários
// ficam em `test/fumaca/cenarios_de_fumaca.dart` e também rodam no `flutter test`, sem aparelho.

import 'package:integration_test/integration_test.dart';

import '../test/fumaca/cenarios_de_fumaca.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registrarCenariosDeFumaca();
}
