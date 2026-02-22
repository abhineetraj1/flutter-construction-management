import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class UserProfile {
  String name;
  String email;
  String password;

  UserProfile({required this.name, required this.email, required this.password});

  Map<String, dynamic> toJson() => {'name': name, 'email': email, 'password': password};

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    name: json['name'],
    email: json['email'],
    password: json['password'],
  );
}

class Transaction {
  final String id;
  final DateTime date;
  final double amount;
  final String description;

  Transaction({
    required this.id,
    required this.date,
    required this.amount,
    required this.description,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'amount': amount,
    'description': description,
  };

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
    id: json['id'],
    date: DateTime.parse(json['date']),
    amount: json['amount'],
    description: json['description'],
  );
}

class InventoryItem {
  final String id;
  final DateTime date;
  final String name;
  final int quantity;
  final double cost;

  InventoryItem({
    required this.id,
    required this.date,
    required this.name,
    required this.quantity,
    required this.cost,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'name': name,
    'quantity': quantity,
    'cost': cost,
  };

  factory InventoryItem.fromJson(Map<String, dynamic> json) => InventoryItem(
    id: json['id'],
    date: DateTime.parse(json['date']),
    name: json['name'],
    quantity: json['quantity'],
    cost: json['cost'],
  );
}

class Consumption {
  final String id;
  final DateTime date;
  final String itemId;
  final int quantity;

  Consumption({
    required this.id,
    required this.date,
    required this.itemId,
    required this.quantity,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'itemId': itemId,
    'quantity': quantity,
  };

  factory Consumption.fromJson(Map<String, dynamic> json) => Consumption(
    id: json['id'],
    date: DateTime.parse(json['date']),
    itemId: json['itemId'],
    quantity: json['quantity'],
  );
}

class Project {
  final String id;
  final String name;
  final double budget;
  final List<Transaction> transactions;
  final List<InventoryItem> inventory;
  final List<Consumption> consumptions;

  Project({
    required this.id,
    required this.name,
    required this.budget,
    List<Transaction>? transactions,
    List<InventoryItem>? inventory,
    List<Consumption>? consumptions,
  })  : transactions = transactions ?? [],
        inventory = inventory ?? [],
        consumptions = consumptions ?? [];

  double get totalSpent => transactions.fold(0.0, (sum, item) => sum + item.amount);

  int getInventoryQuantity(String itemId) {
    final added = inventory
        .where((i) => i.id == itemId)
        .fold(0, (sum, item) => sum + item.quantity);
    final consumed = consumptions
        .where((c) => c.itemId == itemId)
        .fold(0, (sum, item) => sum + item.quantity);
    return added - consumed;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'budget': budget,
    'transactions': transactions.map((x) => x.toJson()).toList(),
    'inventory': inventory.map((x) => x.toJson()).toList(),
    'consumptions': consumptions.map((x) => x.toJson()).toList(),
  };

  factory Project.fromJson(Map<String, dynamic> json) => Project(
    id: json['id'],
    name: json['name'],
    budget: json['budget'],
    transactions: (json['transactions'] as List?)
        ?.map((x) => Transaction.fromJson(x))
        .toList() ?? [],
    inventory: (json['inventory'] as List?)
        ?.map((x) => InventoryItem.fromJson(x))
        .toList() ?? [],
    consumptions: (json['consumptions'] as List?)
        ?.map((x) => Consumption.fromJson(x))
        .toList() ?? [],
  );

  double get averageDailySpend {
    if (transactions.isEmpty) return 0.0;
    
    var sorted = List<Transaction>.from(transactions)..sort((a, b) => a.date.compareTo(b.date));
    final start = sorted.first.date;
    final end = sorted.last.date;
    final days = end.difference(start).inDays + 1;

    return totalSpent / (days > 0 ? days : 1);
  }

  int get daysUntilBudgetDepleted {
    final avg = averageDailySpend;
    if (avg <= 0) return 999;
    final remaining = budget - totalSpent;
    if (remaining <= 0) return 0;
    return (remaining / avg).floor();
  }

  bool isAnomaly(Transaction t) {
    if (transactions.isEmpty) return false;
    
    final similar = transactions.where((x) => 
      x.id != t.id && 
      x.description.toLowerCase().trim() == t.description.toLowerCase().trim()
    ).toList();

    if (similar.isEmpty) return false;

    final avg = similar.fold(0.0, (sum, x) => sum + x.amount) / similar.length;
    
    return t.amount > (avg * 3);
  }
}

class ProjectProvider extends ChangeNotifier {
  final _storage = const FlutterSecureStorage();
  List<Project> _projects = [];
  UserProfile? _user;
  bool _isLoggedIn = false;

  List<Project> get projects => _projects;
  UserProfile? get user => _user;
  bool get isLoggedIn => _isLoggedIn;

  Future<void> loadData() async {
    try {
      String? userJson = await _storage.read(key: 'user_profile');
      if (userJson != null) {
        _user = UserProfile.fromJson(json.decode(userJson));
      }

      String? data = await _storage.read(key: 'construction_projects');
      if (data != null) {
        Iterable l = json.decode(data);
        _projects = List<Project>.from(l.map((model) => Project.fromJson(model)));
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading data: $e');
    }
  }

  Future<bool> register(String name, String email, String password) async {
    _user = UserProfile(name: name, email: email, password: password);
    await _storage.write(key: 'user_profile', value: json.encode(_user!.toJson()));
    _isLoggedIn = true;
    notifyListeners();
    return true;
  }

  Future<bool> login(String email, String password) async {
    if (_user != null && _user!.email == email && _user!.password == password) {
      _isLoggedIn = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  void logout() {
    _isLoggedIn = false;
    notifyListeners();
  }

  Future<void> updatePassword(String newPassword) async {
    if (_user != null) {
      _user!.password = newPassword;
      await _storage.write(key: 'user_profile', value: json.encode(_user!.toJson()));
      notifyListeners();
    }
  }

  Future<void> _saveData() async {
    try {
      String data = json.encode(_projects.map((e) => e.toJson()).toList());
      await _storage.write(key: 'construction_projects', value: data);
      notifyListeners();
    } catch (e) {
      debugPrint('Error saving data: $e');
    }
  }

  Future<void> addProject(Project project) async {
    _projects.add(project);
    await _saveData();
  }

  Future<void> deleteProject(String id) async {
    _projects.removeWhere((p) => p.id == id);
    await _saveData();
  }

  Future<void> addTransaction(String projectId, Transaction transaction) async {
    final index = _projects.indexWhere((p) => p.id == projectId);
    if (index != -1) {
      _projects[index].transactions.add(transaction);
      await _saveData();
    }
  }

  Future<void> deleteTransaction(String projectId, String transactionId) async {
    final index = _projects.indexWhere((p) => p.id == projectId);
    if (index != -1) {
      _projects[index].transactions.removeWhere((t) => t.id == transactionId);
      await _saveData();
    }
  }

  Future<void> addInventory(String projectId, InventoryItem item) async {
    final index = _projects.indexWhere((p) => p.id == projectId);
    if (index != -1) {
      _projects[index].inventory.add(item);
      await _saveData();
    }
  }

  Future<void> deleteInventory(String projectId, String itemId) async {
    final index = _projects.indexWhere((p) => p.id == projectId);
    if (index != -1) {
      _projects[index].inventory.removeWhere((i) => i.id == itemId);
      _projects[index].consumptions.removeWhere((c) => c.itemId == itemId);
      await _saveData();
    }
  }

  Future<void> consumeInventory(String projectId, Consumption consumption) async {
    final index = _projects.indexWhere((p) => p.id == projectId);
    if (index != -1) {
      _projects[index].consumptions.add(consumption);
      await _saveData();
    }
  }
}

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProjectProvider()..loadData()),
      ],
      child: MaterialApp(
        title: 'Construction Manager',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.indigo,
            secondary: Colors.amber,
            brightness: Brightness.light,
            surface: Colors.grey[50],
          ),
          useMaterial3: true,
          appBarTheme: AppBarTheme(
            centerTitle: true,
            backgroundColor: Colors.indigo.shade50,
            elevation: 0,
            titleTextStyle: const TextStyle(color: Colors.indigo, fontSize: 22, fontWeight: FontWeight.bold),
            iconTheme: const IconThemeData(color: Colors.indigo),
          ),
          inputDecorationTheme: InputDecorationTheme(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade200)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Colors.indigo, width: 2)),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 2,
            ),
          ),
          floatingActionButtonTheme: FloatingActionButtonThemeData(
            backgroundColor: Colors.indigo,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        home: const AuthWrapper(),
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, child) {
        if (provider.isLoggedIn) {
          return const ProjectListScreen();
        }
        return const AuthScreen();
      },
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo.shade50,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.construction, size: 80, color: Colors.indigo.shade800),
              const SizedBox(height: 24),
              Text(
                _isLogin ? 'Welcome Back' : 'Create Account',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.indigo.shade900,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 32),
              Card(
                elevation: 4,
                shadowColor: Colors.indigo.withOpacity(0.2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        if (!_isLogin) ...[
                          TextFormField(
                            controller: _nameController,
                            decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline)),
                            validator: (v) => v!.isEmpty ? 'Required' : null,
                          ),
                          const SizedBox(height: 16),
                        ],
                        TextFormField(
                          controller: _emailController,
                          decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
                          validator: (v) => v!.isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline)),
                          obscureText: true,
                          validator: (v) => v!.length < 6 ? 'Min 6 chars' : null,
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _submit,
                            child: Text(_isLogin ? 'Login' : 'Sign Up', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        if (_isLogin)
                          TextButton(
                            onPressed: _showResetPasswordDialog,
                            child: const Text('Forgot Password?'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => setState(() => _isLogin = !_isLogin),
                child: Text(
                  _isLogin ? 'New here? Create Account' : 'Already have an account? Login',
                  style: TextStyle(color: Colors.indigo.shade700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      final provider = context.read<ProjectProvider>();
      bool success;
      if (_isLogin) {
        success = await provider.login(_emailController.text, _passwordController.text);
        if (!success && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid credentials')));
        }
      } else {
        success = await provider.register(_nameController.text, _emailController.text, _passwordController.text);
      }
    }
  }

  void _showResetPasswordDialog() {
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Verify your email to reset password.'),
            const SizedBox(height: 16),
            TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 16),
            TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'New Password'), obscureText: true),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final provider = context.read<ProjectProvider>();
              if (provider.user?.email == emailCtrl.text) {
                provider.updatePassword(passCtrl.text);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password updated! Login now.')));
              } else {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Email not found or mismatch.')));
              }
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }
}

class ProjectListScreen extends StatelessWidget {
  const ProjectListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
          ),
        ],
      ),
      body: Consumer<ProjectProvider>(
        builder: (context, provider, child) {
          if (provider.projects.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_open, size: 80, color: Colors.indigo.shade100),
                  const SizedBox(height: 16),
                  Text('No projects yet', style: TextStyle(fontSize: 20, color: Colors.indigo.shade300, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Text('Tap + to start a new project', style: TextStyle(color: Colors.grey[500])),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: provider.projects.length,
            itemBuilder: (context, index) {
              final project = provider.projects[index];
              final spent = project.totalSpent;
              final progress = project.budget > 0 ? spent / project.budget : 0.0;
              final isOverBudget = spent > project.budget;

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                elevation: 2,
                shadowColor: Colors.black12,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ProjectDetailScreen(projectId: project.id),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                project.name,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.more_vert, color: Colors.grey[400]),
                              onPressed: () => _confirmDelete(context, provider, project.id),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Spent: \$${spent.toStringAsFixed(2)}',
                              style: TextStyle(
                                color: isOverBudget ? Colors.red : Colors.black87,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Budget: \$${project.budget.toStringAsFixed(2)}',
                              style: const TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress.clamp(0.0, 1.0),
                            color: isOverBudget ? Colors.red : Colors.green,
                            backgroundColor: Colors.grey[100],
                            minHeight: 8,
                          ),
                        ),
                        if (isOverBudget)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              'Over Budget by \$${(spent - project.budget).toStringAsFixed(2)}',
                              style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddProjectDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _confirmDelete(BuildContext context, ProjectProvider provider, String projectId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Project?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              provider.deleteProject(projectId);
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showAddProjectDialog(BuildContext context) {
    final nameController = TextEditingController();
    final budgetController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Project', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 16),
            TextField(
              controller: budgetController,
              decoration: const InputDecoration(labelText: 'Budget'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text;
              final budget = double.tryParse(budgetController.text) ?? 0.0;
              if (name.isNotEmpty && budget > 0) {
                context.read<ProjectProvider>().addProject(Project(
                  id: const Uuid().v4(),
                  name: name,
                  budget: budget,
                ));
                Navigator.pop(context);
              }
            },
            child: const Text('Create Project'),
          ),
        ],
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<ProjectProvider>().user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: CircleAvatar(
              radius: 50,
              backgroundColor: Colors.indigo.shade100,
              child: Text(
                user?.name.substring(0, 1).toUpperCase() ?? 'U',
                style: TextStyle(fontSize: 40, color: Colors.indigo.shade800, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 24),
          ListTile(
            leading: const Icon(Icons.person, color: Colors.indigo),
            title: const Text('Name'),
            subtitle: Text(user?.name ?? 'N/A', style: const TextStyle(fontSize: 16)),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.email, color: Colors.indigo),
            title: const Text('Email'),
            subtitle: Text(user?.email ?? 'N/A', style: const TextStyle(fontSize: 16)),
          ),
          const Divider(),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () {
              context.read<ProjectProvider>().logout();
              Navigator.pop(context);
            },
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade400),
          ),
        ],
      ),
    );
  }
}

class ProjectDetailScreen extends StatelessWidget {
  final String projectId;

  const ProjectDetailScreen({super.key, required this.projectId});

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, child) {
        final project = provider.projects.firstWhere(
          (p) => p.id == projectId,
          orElse: () => Project(id: '', name: 'Not Found', budget: 0),
        );

        if (project.id.isEmpty) return const Scaffold(body: Center(child: Text('Project not found')));

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(project.name),
              bottom: TabBar(
                indicatorColor: Colors.indigo,
                labelColor: Colors.indigo,
                unselectedLabelColor: Colors.grey,
                tabs: const [
                  Tab(text: 'Overview'),
                  Tab(text: 'Expenses'),
                  Tab(text: 'Inventory'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _OverviewTab(project: project),
                _TransactionsTab(project: project),
                _InventoryTab(project: project),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OverviewTab extends StatelessWidget {
  final Project project;
  const _OverviewTab({required this.project});

  @override
  Widget build(BuildContext context) {
    final spent = project.totalSpent;
    final remaining = project.budget - spent;
    final isOverBudget = remaining < 0;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: ListView(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Text('Budget Overview', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 20),
                  AspectRatio(
                    aspectRatio: 1.5,
                    child: CustomPaint(
                      painter: BudgetPieChartPainter(
                        spent: spent,
                        budget: project.budget,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildSummaryRow('Total Budget', '\$${project.budget.toStringAsFixed(2)}'),
                  const Divider(),
                  _buildSummaryRow('Total Spent', '\$${spent.toStringAsFixed(2)}'),
                  const Divider(),
                  _buildSummaryRow(
                    'Remaining',
                    '\$${remaining.toStringAsFixed(2)}',
                    valueColor: isOverBudget ? Colors.red : Colors.green,
                    isBold: true,
                  ),
                  if (isOverBudget)
                    const Padding(
                      padding: EdgeInsets.only(top: 8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.warning, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Budget Exceeded!', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildAIInsights(context),
        ],
      ),
    );
  }

  Widget _buildAIInsights(BuildContext context) {
    final avgSpend = project.averageDailySpend;
    final daysLeft = project.daysUntilBudgetDepleted;
    final hasData = project.transactions.isNotEmpty;

    return Card(
      color: Colors.indigo.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Colors.indigo.shade100)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: Colors.indigo.shade700),
                const SizedBox(width: 8),
                Text('AI Insights', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo.shade900)),
              ],
            ),
            const SizedBox(height: 12),
            if (!hasData)
              const Text('Add expenses to see predictions.', style: TextStyle(color: Colors.grey))
            else ...[
              _buildInsightRow(
                'Daily Burn Rate', 
                '\$${avgSpend.toStringAsFixed(2)} / day',
                Icons.trending_up,
              ),
              const SizedBox(height: 8),
              _buildInsightRow(
                'Budget Depletion', 
                daysLeft > 365 ? '> 1 Year' : '$daysLeft days remaining',
                Icons.timer_outlined,
                isWarning: daysLeft < 7 && daysLeft > 0,
              ),
              if (daysLeft == 0 && project.budget > project.totalSpent)
                 const Padding(
                   padding: EdgeInsets.only(top: 8.0),
                   child: Text('Budget is safe at current rate.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                 ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInsightRow(String label, String value, IconData icon, {bool isWarning = false}) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.indigo.shade400),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 15, color: Colors.black87))),
        Text(
          value, 
          style: TextStyle(
            fontSize: 15, 
            fontWeight: FontWeight.bold, 
            color: isWarning ? Colors.red : Colors.indigo.shade900
          )
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value, {Color? valueColor, bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 16, color: Colors.grey)),
          Text(value, style: TextStyle(fontSize: 16, color: valueColor ?? Colors.black87, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }
}

class BudgetPieChartPainter extends CustomPainter {
  final double spent;
  final double budget;

  BudgetPieChartPainter({required this.spent, required this.budget});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width / 2, size.height / 2) * 0.8;
    final strokeWidth = 20.0;
    
    final bgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = Colors.grey.shade100;

    canvas.drawCircle(center, radius, bgPaint);

    final fgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = spent > budget ? Colors.red : Colors.green;
    
    double sweepAngle = (spent / (budget == 0 ? 1 : budget)) * 2 * pi;
    if (sweepAngle > 2 * pi) sweepAngle = 2 * pi;

    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -pi / 2, sweepAngle, false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _TransactionsTab extends StatelessWidget {
  final Project project;
  const _TransactionsTab({required this.project});

  @override
  Widget build(BuildContext context) {
    if (project.transactions.isEmpty) {
      return Scaffold(
        body: const Center(child: Text('No transactions yet', style: TextStyle(color: Colors.grey))),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _showAddTransactionDialog(context),
          child: const Icon(Icons.add),
        ),
      );
    }
    return Scaffold(
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: project.transactions.length,
        itemBuilder: (context, index) {
          final t = project.transactions[index];
          final isAnomaly = project.isAnomaly(t);
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.amber.shade100,
                child: Icon(Icons.attach_money, color: Colors.amber.shade900),
              ),
              title: Text(t.description, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(DateFormat.yMMMd().format(t.date)),
                  if (isAnomaly)
                    const Text('⚠️ Suspiciously high cost', 
                      style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)
                    ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('-\$${t.amount.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20, color: Colors.grey),
                    onPressed: () => context.read<ProjectProvider>().deleteTransaction(project.id, t.id),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddTransactionDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showAddTransactionDialog(BuildContext context) {
    final descController = TextEditingController();
    final amountController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Transaction'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (Platform.isAndroid || Platform.isIOS)
              ElevatedButton.icon(
                onPressed: () => _scanReceipt(context, descController, amountController),
                icon: const Icon(Icons.camera_alt),
                label: const Text('Scan Receipt'),
              ),
            const SizedBox(height: 16),
            TextField(controller: descController, decoration: const InputDecoration(labelText: 'Description')),
            const SizedBox(height: 16),
            TextField(
              controller: amountController,
              decoration: const InputDecoration(labelText: 'Amount'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final desc = descController.text;
              final amount = double.tryParse(amountController.text) ?? 0.0;
              if (desc.isNotEmpty && amount > 0) {
                context.read<ProjectProvider>().addTransaction(
                  project.id,
                  Transaction(
                    id: const Uuid().v4(),
                    date: DateTime.now(),
                    amount: amount,
                    description: desc,
                  ),
                );
                Navigator.pop(context);
              }
            },
            child: const Text('Add Expense'),
          ),
        ],
      ),
    );
  }

  Future<void> _scanReceipt(BuildContext context, TextEditingController descCtrl, TextEditingController amountCtrl) async {
    final ImagePicker picker = ImagePicker();
    try {
      final XFile? photo = await picker.pickImage(source: ImageSource.camera);
      if (photo == null) return;

      final inputImage = InputImage.fromFilePath(photo.path);
      final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);

      double maxAmount = 0.0;
      String bestDesc = "";

      for (TextBlock block in recognizedText.blocks) {
        for (TextLine line in block.lines) {
          final matches = RegExp(r'\d+\.\d{2}').allMatches(line.text);
          for (final m in matches) {
            double? val = double.tryParse(m.group(0)!);
            if (val != null && val > maxAmount) {
              maxAmount = val;
            }
          }
          if (bestDesc.isEmpty && line.text.trim().length > 3 && !line.text.contains(RegExp(r'\d'))) {
            bestDesc = line.text;
          }
        }
      }

      if (maxAmount > 0) amountCtrl.text = maxAmount.toStringAsFixed(2);
      if (bestDesc.isNotEmpty) descCtrl.text = bestDesc;

      textRecognizer.close();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not read receipt')));
    }
  }
}

class _InventoryTab extends StatelessWidget {
  final Project project;
  const _InventoryTab({required this.project});

  @override
  Widget build(BuildContext context) {
    final uniqueItemNames = project.inventory.map((e) => e.name).toSet().toList();
    
    if (uniqueItemNames.isEmpty) {
      return Scaffold(
        body: const Center(child: Text('Inventory is empty', style: TextStyle(color: Colors.grey))),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _showAddInventoryDialog(context),
          child: const Icon(Icons.add),
        ),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: uniqueItemNames.length,
              itemBuilder: (context, index) {
                final name = uniqueItemNames[index];
                final added = project.inventory.where((i) => i.name == name).fold(0, (sum, i) => sum + i.quantity);
                
                return Card(
                  child: ExpansionTile(
                    shape: const Border(),
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Total Purchased: $added units'),
                    children: project.inventory.where((i) => i.name == name).map((item) {
                      final currentStock = project.getInventoryQuantity(item.id);
                      return ListTile(
                        title: Text('Batch: ${DateFormat.yMMMd().format(item.date)}'),
                        subtitle: Text('Cost: \$${item.cost} | Initial: ${item.quantity}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: currentStock > 0 ? Colors.green.shade50 : Colors.red.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text('Stock: $currentStock', style: TextStyle(color: currentStock > 0 ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: currentStock > 0 ? () => _showConsumeDialog(context, item) : null,
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.grey),
                              onPressed: () => context.read<ProjectProvider>().deleteInventory(project.id, item.id),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddInventoryDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showAddInventoryDialog(BuildContext context) {
    final nameController = TextEditingController();
    final qtyController = TextEditingController();
    final costController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Inventory'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Item Name')),
            const SizedBox(height: 16),
            TextField(controller: qtyController, decoration: const InputDecoration(labelText: 'Quantity'), keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            TextField(controller: costController, decoration: const InputDecoration(labelText: 'Total Cost'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text;
              final qty = int.tryParse(qtyController.text) ?? 0;
              final cost = double.tryParse(costController.text) ?? 0.0;
              if (name.isNotEmpty && qty > 0) {
                context.read<ProjectProvider>().addInventory(
                  project.id,
                  InventoryItem(
                    id: const Uuid().v4(),
                    date: DateTime.now(),
                    name: name,
                    quantity: qty,
                    cost: cost,
                  ),
                );
                Navigator.pop(context);
              }
            },
            child: const Text('Add Inventory'),
          ),
        ],
      ),
    );
  }

  void _showConsumeDialog(BuildContext context, InventoryItem item) {
    final qtyController = TextEditingController();
    final max = project.getInventoryQuantity(item.id);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Consume ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Available: $max'),
            const SizedBox(height: 16),
            TextField(controller: qtyController, decoration: const InputDecoration(labelText: 'Quantity to Consume'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final qty = int.tryParse(qtyController.text) ?? 0;
              if (qty > 0 && qty <= max) {
                context.read<ProjectProvider>().consumeInventory(
                  project.id,
                  Consumption(
                    id: const Uuid().v4(),
                    date: DateTime.now(),
                    itemId: item.id,
                    quantity: qty,
                  ),
                );
                Navigator.pop(context);
              }
            },
            child: const Text('Consume'),
          ),
        ],
      ),
    );
  }
}
