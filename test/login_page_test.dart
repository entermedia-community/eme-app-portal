import 'dart:ui' show Size;

import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:eme_app_portal/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A signed-out auth service so the app renders the login page without
/// touching the network or device key storage.
class _FakeAuthService implements IAuthService {
  @override
  Future<SendUserCodeResult> sendUserCode({
    required String email,
    String? firstName,
    String? lastName,
  }) async =>
      throw UnimplementedError();

  @override
  Future<LoginResult> loginWithCode({
    required String email,
    required String code,
  }) async => throw UnimplementedError();

  @override
  Future<List<EmUser>> searchUsers(String query) async => const [];

  @override
  Future<EmUser?> checkAuthSession() async => null;

  @override
  Future<EmUser?> getCurrentUser() async => null;

  @override
  Future<String?> getAuthToken() async => null;

  @override
  Future<FirebaseCredentials?> getFirebaseCredentials() async => null;

  @override
  Future<bool> refreshToken() async => false;

  @override
  Future<void> authenticateRemoteServer(String serverMediaDbUrl) async {}

  @override
  Future<void> logout() async {}

  @override
  Future<bool> isAuthenticated() async => false;

  @override
  Future<void> saveUserFields(
    List<MapEntry<String, String>> fields, {
    MultipartFile? portrait,
  }) async {}
}

void main() {
  testWidgets('signed-out user sees the login page', (tester) async {
    tester.view.physicalSize = const Size(480, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(_FakeAuthService())],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Email me a code'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
  });
}
