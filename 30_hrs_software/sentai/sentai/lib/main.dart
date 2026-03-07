import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'dart:math';

// Consolidated Firebase Options
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android: return android;
      case TargetPlatform.iOS: return ios;
      default: return android;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBJOxkvXNd1ePFKMHZuHIDryofVfXgiguA',
    appId: '1:59530874793:web:208d34e3bc35ffa8233eb8',
    messagingSenderId: '59530874793',
    projectId: 'sentai-6a1ec',
    authDomain: 'sentai-6a1ec.firebaseapp.com',
    storageBucket: 'sentai-6a1ec.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBJOxkvXNd1ePFKMHZuHIDryofVfXgiguA', // Use Web API Key for development
    appId: '1:59530874793:android:94e4cba9509cdfbd233eb8',
    messagingSenderId: '59530874793',
    projectId: 'sentai-6a1ec',
    storageBucket: 'sentai-6a1ec.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBJOxkvXNd1ePFKMHZuHIDryofVfXgiguA', // Use Web API Key for development
    appId: '1:59530874793:android:94e4cba9509cdfbd233eb8',
    messagingSenderId: '59530874793',
    projectId: 'sentai-6a1ec',
    storageBucket: 'sentai-6a1ec.firebasestorage.app',
    iosBundleId: 'com.example.cropcare',
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    debugPrint("Firebase initialization failed: $e");
  }
  runApp(const SentaiApp());
}

class SentaiApp extends StatelessWidget {
  const SentaiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sentai Appeal App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, primary: const Color(0xFF1A1A1A)),
        useMaterial3: true,
      ),
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          debugPrint("AuthWrapper: Waiting for auth state...");
          return const Scaffold(body: Center(child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text("Connecting to Sentai Services..."),
            ],
          )));
        }
        if (snapshot.hasError) {
          debugPrint("AuthWrapper error: ${snapshot.error}");
          return Scaffold(body: Center(child: Text("Connection Error: ${snapshot.error}")));
        }
        debugPrint("AuthWrapper: State received, hasData: ${snapshot.hasData}");
        return snapshot.hasData ? const AppealFormScreen() : const LoginScreen();
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _isSignUp = false;

  void _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    if (email.isEmpty || password.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      if (_isSignUp) {
        UserCredential creds = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
        await FirebaseFirestore.instance.collection('users').doc(creds.user!.uid).set({
          'email': email,
          'role': 'customer',
          'created_at': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.asset('assets/logo.png', height: 100, errorBuilder: (c, e, s) => const Icon(Icons.security, size: 80, color: Colors.deepPurple)),
              const SizedBox(height: 16),
              Text(_isSignUp ? 'Create Account' : 'Sentai Appeal', textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
              const SizedBox(height: 32),
              TextField(controller: _emailController, decoration: const InputDecoration(labelText: 'Gmail Account', border: OutlineInputBorder())),
              const SizedBox(height: 16),
              TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.black, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16)),
                child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : Text(_isSignUp ? 'SIGN UP' : 'SIGN IN'),
              ),
              TextButton(onPressed: () => setState(() => _isSignUp = !_isSignUp), child: Text(_isSignUp ? 'Back to Login' : 'New? Create Account')),
            ],
          ),
        ),
      ),
    );
  }
}

class AppealFormScreen extends StatefulWidget {
  const AppealFormScreen({super.key});

  @override
  State<AppealFormScreen> createState() => _AppealFormScreenState();
}

class _AppealFormScreenState extends State<AppealFormScreen> {
  final _ticketIdController = TextEditingController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _descController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _generateRandomTicketId();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) _emailController.text = user.email ?? '';
  }

  void _generateRandomTicketId() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random();
    _ticketIdController.text = 'TK-' + String.fromCharCodes(Iterable.generate(8, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
  }

  void _submit() async {
    if (_nameController.text.isEmpty || _descController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill in all fields')));
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      await FirebaseFirestore.instance.collection('trash').add({
        'ticket_id': _ticketIdController.text.trim(),
        'customer_name': _nameController.text.trim(),
        'customer_email': _emailController.text.trim(),
        'issue_description': _descController.text.trim(),
        'status': 'Open',
        'timestamp': FieldValue.serverTimestamp(),
      });
      _nameController.clear();
      _descController.clear();
      _generateRandomTicketId(); // Generate a new ID for the next submission
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Appeal Submitted Successfully!'), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving to Firestore: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Appeal Form', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [IconButton(onPressed: () => FirebaseAuth.instance.signOut(), icon: const Icon(Icons.logout))],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _ticketIdController, 
              readOnly: true, 
              decoration: const InputDecoration(labelText: 'Ticket ID (Auto-generated)', border: OutlineInputBorder(), fillColor: Color(0xFFF5F5F5), filled: true)
            ),
            const SizedBox(height: 16),
            TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Customer Name', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            TextField(
              controller: _emailController, 
              readOnly: true, 
              decoration: const InputDecoration(labelText: 'Gmail Account', border: OutlineInputBorder(), fillColor: Color(0xFFF5F5F5), filled: true)
            ),
            const SizedBox(height: 16),
            TextField(controller: _descController, maxLines: 5, decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder())),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.black, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16)),
              child: _isSubmitting ? const CircularProgressIndicator(color: Colors.white) : const Text('SUBMIT APPEAL'),
            ),
          ],
        ),
      ),
    );
  }
}
