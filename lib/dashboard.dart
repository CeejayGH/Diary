import 'package:diary/gallery.dart';
import 'package:diary/weather.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'diary.dart';
import 'login.dart';
import 'weather.dart';
import 'profile.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'InkWave Diary',
      theme: ThemeData(
        primarySwatch: Colors.teal,
        fontFamily: 'Roboto',
      ),
      home: const LoginScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  final List<Widget> _screens = [
    const DashboardContent(),
    const DiaryScreen(),
    const WeatherScreen(),
    const MediaGalleryScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Logout',
            style: TextStyle(
              color: Color(0xFF2C5F66),
              fontWeight: FontWeight.w600,
            ),
          ),
          content: const Text(
            'Are you sure you want to logout?',
            style: TextStyle(
              color: Color(0xFF2C5F66),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Color(0xFF7DBCC3),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                FirebaseAuth.instance.signOut();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                  (Route<dynamic> route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2C5F66),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Logout',
                style: TextStyle(
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF7DBCC3),
      body: _screens[_selectedIndex],
      bottomNavigationBar: Container(
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.9),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: _onItemTapped,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedItemColor: const Color(0xFF2C5F66),
            unselectedItemColor: const Color(0xFF7DBCC3).withOpacity(0.6),
            showSelectedLabels: false,
            showUnselectedLabels: false,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home, size: 28),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.book, size: 28),
                label: 'Diary',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.cloud_outlined, size: 28),
                label: 'Weather',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.image_outlined, size: 28),
                label: 'Gallery',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardContent extends StatefulWidget {
  const DashboardContent({super.key});

  @override
  State<DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<DashboardContent> {
  DateTime _currentDateTime = DateTime.now();
  late Timer _timer;
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  final FirebaseDatabase _database = FirebaseDatabase.instance;
  
  // Add a key to force rebuild when needed
  final UniqueKey _streamKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      setState(() {
        _currentDateTime = DateTime.now();
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String get _formattedMonth {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[_currentDateTime.month - 1];
  }

  String get _formattedTime {
    final hour = _currentDateTime.hour;
    final minute = _currentDateTime.minute;
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    final displayMinute = minute.toString().padLeft(2, '0');
    return '$displayHour:$displayMinute $period';
  }

  String get _formattedDate => '${_currentDateTime.day}';
  String get _formattedYear => '${_currentDateTime.year}';

  String get _dayNightEmoji {
    final hour = _currentDateTime.hour;
    if (hour >= 6 && hour < 18) {
      return '☀️';
    } else {
      return '🌙';
    }
  }

  String get _userName {
    if (_currentUser?.displayName != null && _currentUser!.displayName!.isNotEmpty) {
      return _currentUser!.displayName!;
    } else if (_currentUser?.email != null) {
      return _currentUser!.email!.split('@')[0];
    } else {
      return 'User';
    }
  }

  void _showMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                offset: const Offset(0, 4),
            ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.person,
                    color: Color(0xFF2C5F66),
                  ),
                  title: const Text(
                    'Soon',
                    style: TextStyle(
                      color: Color(0xFF2C5F66),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const ProfileScreen()),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.settings,
                    color: Color(0xFF2C5F66),
                  ),
                  title: const Text(
                    'Soon',
                    style: TextStyle(
                      color: Color(0xFF2C5F66),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.logout,
                    color: Colors.red,
                  ),
                  title: const Text(
                    'Logout',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _showLogoutDialog(context);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Logout',
            style: TextStyle(
              color: Color(0xFF2C5F66),
              fontWeight: FontWeight.w600,
            ),
          ),
          content: const Text(
            'Are you sure you want to logout?',
            style: TextStyle(
              color: Color(0xFF2C5F66),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Color(0xFF7DBCC3),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                FirebaseAuth.instance.signOut();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                  (Route<dynamic> route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2C5F66),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Logout',
                style: TextStyle(
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Helper method to format date for display
  String _formatDisplayDate(DateTime date) {
    return '${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome!',
                        style: TextStyle(
                          fontSize: MediaQuery.of(context).size.width > 600 ? 36 : 28,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF2C5F66),
                        ),
                      ),
                      Text(
                        _userName,
                        style: TextStyle(
                          fontSize: MediaQuery.of(context).size.width > 600 ? 36 : 28,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF2C5F66),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _showMenu(context),
                  icon: const Icon(
                    Icons.menu,
                    color: Color(0xFF2C5F66),
                    size: 32,
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 32),
            
            LayoutBuilder(
              builder: (context, constraints) {
                return Row(
                  children: [
                    Expanded(child: _buildDateCard()),
                    const SizedBox(width: 16),
                    Expanded(child: _buildTimeCard()),
                  ],
                );
              },
            ),
            
            const SizedBox(height: 32),
            
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recent Diary Entries',
                        style: TextStyle(
                          fontSize: MediaQuery.of(context).size.width > 600 ? 24 : 20,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF2C5F66),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: _currentUser != null 
                          ? _buildRecentEntriesStream()
                          : Center(
                              child: Text(
                                'Please login to view your diary',
                                style: TextStyle(
                                  fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentEntriesStream() {
    return StreamBuilder<DatabaseEvent>(
      key: _streamKey, // Use key to control rebuilds
      stream: _database
          .ref('users/${_currentUser!.uid}/diary_entries')
          .orderByChild('timestamp')
          .onValue,
      builder: (context, snapshot) {
        // Show loading only on initial load
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error loading entries',
              style: TextStyle(
                fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
                color: Colors.grey,
              ),
            ),
          );
        }

        final event = snapshot.data;
        if (event == null || event.snapshot.value == null) {
          return Center(
            child: Text(
              'No diary entries yet.\nGo to Diary to create one!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
                color: Colors.grey,
              ),
            ),
          );
        }

        final Map<dynamic, dynamic> map = event.snapshot.value as Map<dynamic, dynamic>;
        List<DiaryEntry> entries = [];
        
        map.forEach((key, value) {
          if (value is Map) {
            entries.add(DiaryEntry.fromRealtime(key.toString(), value));
          }
        });

        // Sort by timestamp descending (newest first)
        entries.sort((a, b) => b.date.compareTo(a.date));

        // Take only the 5 most recent entries
        final recentEntries = entries.take(5).toList();

        if (recentEntries.isEmpty) {
          return Center(
            child: Text(
              'No diary entries yet.\nGo to Diary to create one!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
                color: Colors.grey,
              ),
            ),
          );
        }

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: recentEntries.length,
          itemBuilder: (context, index) {
            final entry = recentEntries[index];
            return GestureDetector(
              onTap: () {
                // Navigate to DiaryScreen with the entry's date pre-selected
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DiaryScreen(
                      initialDate: DateTime(
                        entry.date.year,
                        entry.date.month,
                        entry.date.day,
                      ),
                    ),
                  ),
                );
              },
              child: _buildRecentItem(
                _formatDisplayDate(entry.date),
                entry.content.length > 40 
                    ? '${entry.content.substring(0, 40)}...' 
                    : entry.content,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDateCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _formattedMonth,
            style: TextStyle(
              fontSize: MediaQuery.of(context).size.width > 600 ? 28 : 24,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2C5F66),
            ),
          ),
          Text(
            _formattedDate,
            style: TextStyle(
              fontSize: MediaQuery.of(context).size.width > 600 ? 28 : 24,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2C5F66),
            ),
          ),
          Text(
            _formattedYear,
            style: TextStyle(
              fontSize: MediaQuery.of(context).size.width > 600 ? 28 : 24,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2C5F66),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _dayNightEmoji,
            style: TextStyle(
              fontSize: MediaQuery.of(context).size.width > 600 ? 40 : 36,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _formattedTime,
            style: TextStyle(
              fontSize: MediaQuery.of(context).size.width > 600 ? 24 : 20,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2C5F66),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentItem(String date, String title) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF7DBCC3).withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF2C5F66),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              date,
              style: TextStyle(
                fontSize: MediaQuery.of(context).size.width > 600 ? 14 : 12,
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
                color: const Color(0xFF2C5F66),
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
          const Icon(
            Icons.chevron_right,
            color: Color(0xFF2C5F66),
          ),
        ],
      ),
    );
  }
}

class PlaceholderScreen extends StatelessWidget {
  final String title;
  
  const PlaceholderScreen({super.key, required this.title});
  
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Color(0xFF2C5F66),
          ),
        ),
      ),
    );
  }
}