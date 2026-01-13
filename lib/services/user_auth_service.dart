// services/user_auth_service.dart - Enhanced Firebase Integration
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserAuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Get current logged-in user ID from Firebase
  String? getCurrentUserId() {
    final user = _auth.currentUser;
    return user?.uid;
  }

  /// Check if user is logged in
  bool isLoggedIn() {
    return _auth.currentUser != null;
  }

  /// Get current user email
  String? getCurrentUserEmail() {
    return _auth.currentUser?.email;
  }

  /// Get current user name
  String? getCurrentUserName() {
    return _auth.currentUser?.displayName;
  }

  /// Login user with Firebase
  Future<String?> login(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return credential.user?.uid;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        throw Exception('No user found with this email.');
      } else if (e.code == 'wrong-password') {
        throw Exception('Wrong password provided.');
      } else if (e.code == 'invalid-email') {
        throw Exception('Invalid email address.');
      } else if (e.code == 'user-disabled') {
        throw Exception('This account has been disabled.');
      } else if (e.code == 'invalid-credential') {
        throw Exception('Invalid email or password.');
      }
      throw Exception(e.message ?? 'Login failed');
    } catch (e) {
      throw Exception('An unexpected error occurred: $e');
    }
  }

  /// Register new user with Firebase
  Future<String?> registerUser(
    String email,
    String password,
    String name,
  ) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Update display name
      await credential.user?.updateDisplayName(name);

      // Send email verification
      await credential.user?.sendEmailVerification();

      return credential.user?.uid;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'weak-password') {
        throw Exception('The password provided is too weak.');
      } else if (e.code == 'email-already-in-use') {
        throw Exception('An account already exists for this email.');
      } else if (e.code == 'invalid-email') {
        throw Exception('Invalid email address.');
      }
      throw Exception(e.message ?? 'Registration failed');
    } catch (e) {
      throw Exception('An unexpected error occurred: $e');
    }
  }

  /// Logout user from Firebase
  Future<void> logout() async {
    try {
      await _auth.signOut();
      // Data stays in SharedPreferences with user's UID as key
      // It will be loaded again when they login
    } catch (e) {
      throw Exception('Logout failed: $e');
    }
  }

  /// Update user profile
  Future<void> updateUserProfile({String? name, String? email}) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      if (name != null && name.isNotEmpty) {
        await user.updateDisplayName(name);
      }
      if (email != null && email.isNotEmpty) {
        await user.verifyBeforeUpdateEmail(email);
      }
      await user.reload();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw Exception('Please re-authenticate to update your profile.');
      } else if (e.code == 'email-already-in-use') {
        throw Exception('This email is already in use by another account.');
      }
      throw Exception(e.message ?? 'Failed to update profile');
    } catch (e) {
      throw Exception('Failed to update profile: $e');
    }
  }

  /// Delete user account and all their data
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user logged in');

    final userId = user.uid;
    final prefs = await SharedPreferences.getInstance();

    try {
      // Get all keys that belong to this user
      final allKeys = prefs.getKeys();
      final userKeys = allKeys.where(
        (key) => key.startsWith('user_${userId}_'),
      );

      // Delete all user-specific data from SharedPreferences
      for (final key in userKeys) {
        await prefs.remove(key);
      }

      // Delete Firebase account
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw Exception('Please re-authenticate to delete your account.');
      }
      throw Exception(e.message ?? 'Failed to delete account');
    } catch (e) {
      throw Exception('Failed to delete account: $e');
    }
  }

  /// Get storage key for current user
  String getUserStorageKey(String baseKey) {
    final userId = getCurrentUserId();
    if (userId == null) {
      throw Exception('No user logged in');
    }
    return 'user_${userId}_$baseKey';
  }

  /// Send password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        throw Exception('No user found with this email.');
      } else if (e.code == 'invalid-email') {
        throw Exception('Invalid email address.');
      }
      throw Exception(e.message ?? 'Failed to send reset email');
    } catch (e) {
      throw Exception('An unexpected error occurred: $e');
    }
  }

  /// Re-authenticate user (required before sensitive operations)
  Future<void> reauthenticate(String email, String password) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password') {
        throw Exception('Incorrect password.');
      } else if (e.code == 'invalid-credential') {
        throw Exception('Invalid credentials.');
      }
      throw Exception(e.message ?? 'Re-authentication failed');
    } catch (e) {
      throw Exception('Re-authentication failed: $e');
    }
  }

  /// Change password
  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw Exception('No user logged in');
    }

    try {
      // Re-authenticate first
      await reauthenticate(user.email!, currentPassword);

      // Change password
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'weak-password') {
        throw Exception('The new password is too weak.');
      }
      throw Exception(e.message ?? 'Failed to change password');
    } catch (e) {
      throw Exception('Failed to change password: $e');
    }
  }

  /// Get user data
  Map<String, dynamic>? getUserData() {
    final user = _auth.currentUser;
    if (user == null) return null;

    return {
      'id': user.uid,
      'email': user.email,
      'name': user.displayName,
      'emailVerified': user.emailVerified,
      'createdAt': user.metadata.creationTime?.toIso8601String(),
      'lastSignIn': user.metadata.lastSignInTime?.toIso8601String(),
    };
  }

  /// Stream of auth state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Send email verification
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      if (!user.emailVerified) {
        await user.sendEmailVerification();
      }
    } catch (e) {
      throw Exception('Failed to send verification email: $e');
    }
  }

  /// Reload current user data
  Future<void> reloadUser() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      await user.reload();
    } catch (e) {
      throw Exception('Failed to reload user data: $e');
    }
  }

  /// Check if email is verified
  bool isEmailVerified() {
    return _auth.currentUser?.emailVerified ?? false;
  }

  /// Clear all user data from local storage (for logout or account deletion)
  Future<void> clearLocalUserData(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final allKeys = prefs.getKeys();
    final userKeys = allKeys.where((key) => key.startsWith('user_${userId}_'));

    for (final key in userKeys) {
      await prefs.remove(key);
    }
  }
}
