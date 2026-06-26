import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';

class AuthService {
  static final SupabaseClient _client = Supabase.instance.client;

  /// Get current Supabase user
  static User? get currentUser => _client.auth.currentUser;

  /// Check if logged in
  static bool get isLoggedIn => currentUser != null;

  /// Get current access token (for API calls to FastAPI backend)
  static String? get accessToken => _client.auth.currentSession?.accessToken;

  /// Stream of auth state changes
  static Stream<AuthState> get authStateChanges =>
      _client.auth.onAuthStateChange;

  /// Sign up with email and password
  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    return await _client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
    );
  }

  /// Sign in with email and password
  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Sign in with Google (OAuth)
  static Future<bool> signInWithGoogle() async {
    return await _client.auth.signInWithOAuth(OAuthProvider.google);
  }

  /// Sign out
  static Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Reset password
  static Future<void> resetPassword(String email) async {
    await _client.auth.resetPasswordForEmail(email);
  }

  /// Get user profile from database
  static Future<UserModel?> getProfile() async {
    if (currentUser == null) return null;

    try {
      final response = await _client
          .from('user_profiles')
          .select()
          .eq('id', currentUser!.id)
          .single();

      return UserModel.fromJson(response);
    } catch (e) {
      print('Error fetching profile: $e');
      return null;
    }
  }

  /// Update user profile
  static Future<UserModel?> updateProfile({
    String? fullName,
    double? monthlyIncome,
    String? lifestyle,
    String? locationType,
    List<String>? goals,
    bool? onboardingCompleted,
  }) async {
    if (currentUser == null) return null;

    final updates = <String, dynamic>{};
    if (fullName != null) updates['full_name'] = fullName;
    if (monthlyIncome != null) updates['monthly_income'] = monthlyIncome;
    if (lifestyle != null) updates['lifestyle'] = lifestyle;
    if (locationType != null) updates['location_type'] = locationType;
    if (goals != null) updates['goals'] = goals;
    if (onboardingCompleted != null) {
      updates['onboarding_completed'] = onboardingCompleted;
    }

    try {
      final response = await _client
          .from('user_profiles')
          .update(updates)
          .eq('id', currentUser!.id)
          .select()
          .single();

      return UserModel.fromJson(response);
    } catch (e) {
      print('Error updating profile: $e');
      return null;
    }
  }
}
