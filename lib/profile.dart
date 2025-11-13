import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'dart:io';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _imagePicker = ImagePicker();
  
  // Local storage for posts
  List<Map<String, dynamic>> _localPosts = [];
  File? _selectedImage;
  File? _selectedVideo;
  VideoPlayerController? _videoController;
  final TextEditingController _textController = TextEditingController();

  // Search functionality
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;
  List<String> _following = [];

  @override
  void initState() {
    super.initState();
    _loadLocalPosts();
    _loadFollowingList();
    _debugUsers(); // Add debug to see what users exist
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _textController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // DEBUG FUNCTION - Check what users exist in database
  void _debugUsers() async {
    try {
      final snapshot = await _firestore.collection('users').get();
      print('=== USER DATABASE DEBUG ===');
      print('Total users in database: ${snapshot.docs.length}');
      print('Current user ID: ${_currentUser?.uid}');
      
      for (final doc in snapshot.docs) {
        print('User ID: ${doc.id}');
        print('Data: ${doc.data()}');
        print('Fields: ${doc.data().keys.toList()}');
        print('---');
      }
      print('=== END DEBUG ===');
    } catch (e) {
      print('Debug error: $e');
    }
  }

  // CREATE TEST USERS - Use this if your database is empty
  void _createTestUsers() async {
    try {
      final testUsers = [
        {
          'displayName': 'John Doe',
          'email': 'john@example.com',
          'photoURL': null,
          'following': [],
          'followers': [],
          'createdAt': FieldValue.serverTimestamp(),
        },
        {
          'displayName': 'Jane Smith',
          'email': 'jane@example.com', 
          'photoURL': null,
          'following': [],
          'followers': [],
          'createdAt': FieldValue.serverTimestamp(),
        },
        {
          'displayName': 'Alice Johnson',
          'email': 'alice@example.com',
          'photoURL': null,
          'following': [],
          'followers': [],
          'createdAt': FieldValue.serverTimestamp(),
        },
      ];

      for (final userData in testUsers) {
        // Create a new document with auto-generated ID
        await _firestore.collection('users').add(userData);
      }
      
      _showSuccessSnackbar('Test users created successfully!');
      _debugUsers(); // Show updated database
    } catch (e) {
      _showErrorSnackbar('Error creating test users: $e');
    }
  }

  void _loadLocalPosts() {
    // Load posts from local storage
    setState(() {
      _localPosts = [
        {
          'type': 'text',
          'content': 'Welcome to my profile!',
          'timestamp': DateTime.now().subtract(const Duration(days: 1)),
        },
      ];
    });
  }

  void _loadFollowingList() async {
    if (_currentUser != null) {
      final userDoc = await _firestore.collection('users').doc(_currentUser!.uid).get();
      if (userDoc.exists) {
        final userData = userDoc.data() as Map<String, dynamic>;
        setState(() {
          _following = List<String>.from(userData['following'] ?? []);
        });
      }
    }
  }

  // UPDATED SEARCH FUNCTION - More flexible search
  Future<void> _searchUsers(String query) async {
  print('\n=== SEARCH STARTED ===');
  print('Search query: "$query"');
  
  if (query.isEmpty) {
    print('Query is empty - returning');
    setState(() {
      _searchResults = [];
      _isSearching = false;
    });
    return;
  }

  setState(() {
    _isSearching = true;
  });

  try {
    print('Fetching all users from Firestore...');
    final snapshot = await _firestore.collection('users').get();
    print('Total users in database: ${snapshot.docs.length}');
    
    // Convert query to lowercase for case-insensitive search
    final searchQuery = query.toLowerCase().trim();
    print('Searching for (lowercase): "$searchQuery"');
    
    // Filter locally
    final results = <Map<String, dynamic>>[];
    
    for (final doc in snapshot.docs) {
      // Skip current user
      if (doc.id == _currentUser!.uid) {
        continue;
      }
      
      final data = doc.data();
      print('\nChecking user: ${doc.id}');
      print('User data: ${data['displayName']} | ${data['username']} | ${data['email']}');
      
      // Get field values (convert to lowercase for case-insensitive search)
      final displayName = (data['displayName'] ?? '').toString().toLowerCase().trim();
      final email = (data['email'] ?? '').toString().toLowerCase().trim();
      final username = (data['username'] ?? '').toString().toLowerCase().trim();
      final name = (data['name'] ?? '').toString().toLowerCase().trim();
      
      // Check if any field contains the search query
      final matches = displayName.contains(searchQuery) || 
                     email.contains(searchQuery) ||
                     username.contains(searchQuery) ||
                     name.contains(searchQuery) ||
                     email.split('@')[0].contains(searchQuery);
      
      print('Searching "$searchQuery" in:');
      print('  displayName: "$displayName" -> ${displayName.contains(searchQuery)}');
      print('  username: "$username" -> ${username.contains(searchQuery)}');
      print('  email: "$email" -> ${email.contains(searchQuery)}');
      print('  Overall match: $matches');
      
      if (matches) {
        // Get the best available display name
        String userDisplayName = data['displayName'] ?? 
                                data['username'] ?? 
                                data['name'] ?? 
                                data['email']?.split('@')[0] ?? 
                                'Unknown User';
        
        final result = {
          'uid': doc.id,
          'displayName': userDisplayName,
          'email': data['email'] ?? 'No email',
          'photoURL': data['profileImageUrl'], // Note: your field is profileImageUrl, not photoURL
          'isFollowing': _following.contains(doc.id),
        };
        
        print('✅ ADDING USER TO RESULTS: $userDisplayName');
        results.add(result);
      }
    }

    print('\n=== SEARCH COMPLETE ===');
    print('Found ${results.length} users for query "$query"');
    
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
    
  } catch (e) {
    print('❌ Search error: $e');
    _showErrorSnackbar('Error searching users: $e');
    setState(() {
      _isSearching = false;
    });
  }
}

  Future<void> _followUser(String targetUserId, String targetUserName) async {
    try {
      final currentUserId = _currentUser!.uid;
      
      // Add to current user's following list
      await _firestore.collection('users').doc(currentUserId).update({
        'following': FieldValue.arrayUnion([targetUserId])
      });

      // Add to target user's followers list
      await _firestore.collection('users').doc(targetUserId).update({
        'followers': FieldValue.arrayUnion([currentUserId])
      });

      setState(() {
        _following.add(targetUserId);
        // Update search results to reflect follow status
        final index = _searchResults.indexWhere((user) => user['uid'] == targetUserId);
        if (index != -1) {
          _searchResults[index]['isFollowing'] = true;
        }
      });

      _showSuccessSnackbar('You are now following $targetUserName');
    } catch (e) {
      _showErrorSnackbar('Error following user: $e');
    }
  }

  Future<void> _unfollowUser(String targetUserId, String targetUserName) async {
    try {
      final currentUserId = _currentUser!.uid;
      
      // Remove from current user's following list
      await _firestore.collection('users').doc(currentUserId).update({
        'following': FieldValue.arrayRemove([targetUserId])
      });

      // Remove from target user's followers list
      await _firestore.collection('users').doc(targetUserId).update({
        'followers': FieldValue.arrayRemove([currentUserId])
      });

      setState(() {
        _following.remove(targetUserId);
        // Update search results to reflect unfollow status
        final index = _searchResults.indexWhere((user) => user['uid'] == targetUserId);
        if (index != -1) {
          _searchResults[index]['isFollowing'] = false;
        }
      });

      _showSuccessSnackbar('You unfollowed $targetUserName');
    } catch (e) {
      _showErrorSnackbar('Error unfollowing user: $e');
    }
  }

  void _navigateToUserProfile(Map<String, dynamic> user) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OtherUserProfileScreen(
          userId: user['uid'],
          userName: user['displayName'],
        ),
      ),
    );
  }

  Widget _buildUserSearchResult(Map<String, dynamic> user) {
  return GestureDetector(
    onTap: () => _navigateToUserProfile(user),
    child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // User Avatar - UPDATED to use profileImageUrl
          CircleAvatar(
            radius: 24,
            backgroundColor: const Color(0xFF7DBCC3),
            backgroundImage: user['photoURL'] != null && user['photoURL'].isNotEmpty 
                ? NetworkImage(user['photoURL']) 
                : null,
            child: user['photoURL'] == null || user['photoURL'].isEmpty
                ? const Icon(Icons.person, color: Colors.white, size: 20)
                : null,
          ),
          const SizedBox(width: 16),
          
          // User Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user['displayName'],
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2C5F66),
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user['email'],
                  style: TextStyle(
                    color: const Color(0xFF2C5F66).withOpacity(0.7),
                    fontSize: 12,
                  ),
                ),
                // Debug info - remove this later
                Text(
                  'ID: ${user['uid'].substring(0, 8)}...',
                  style: TextStyle(
                    color: const Color(0xFF2C5F66).withOpacity(0.5),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          
          // Follow/Unfollow Button
          user['isFollowing']
              ? OutlinedButton(
                  onPressed: () => _unfollowUser(user['uid'], user['displayName']),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF2C5F66),
                    side: const BorderSide(color: Color(0xFF2C5F66)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text('Following'),
                )
              : ElevatedButton(
                  onPressed: () => _followUser(user['uid'], user['displayName']),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2C5F66),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text('Follow'),
                ),
        ],
      ),
    ),
  );
}

  void _showSearchDialog() {
    // Debug current state
    print('Current following list: $_following');
    print('Search results count: ${_searchResults.length}');
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Container(
                padding: const EdgeInsets.all(24),
                height: MediaQuery.of(context).size.height * 0.8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Search Header with debug button
                    Row(
                      children: [
                        const Text(
                          'Search Users',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C5F66),
                          ),
                        ),
                        const Spacer(),
                        // Debug button
                        IconButton(
                          onPressed: () {
                            _debugUsers();
                            _showSuccessSnackbar('Check console for user data');
                          },
                          icon: const Icon(Icons.bug_report, color: Color(0xFF2C5F66)),
                          tooltip: 'Debug Users',
                        ),
                        // Create test users button
                        IconButton(
                          onPressed: () {
                            _createTestUsers();
                          },
                          icon: const Icon(Icons.person_add, color: Color(0xFF2C5F66)),
                          tooltip: 'Create Test Users',
                        ),
                        IconButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          icon: const Icon(Icons.close, color: Color(0xFF2C5F66)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    
                    // Search Bar
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search by name, email, or username...',
                        prefixIcon: const Icon(Icons.search, color: Color(0xFF2C5F66)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFF2C5F66)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFF2C5F66)),
                        ),
                      ),
                      onChanged: (value) {
                        _searchUsers(value);
                        setDialogState(() {});
                      },
                    ),
                    const SizedBox(height: 16),
                    
                    // Search Info
                    if (_searchController.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Searching for: "${_searchController.text}"',
                          style: TextStyle(
                            color: const Color(0xFF2C5F66).withOpacity(0.7),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    
                    // Search Results
                    Expanded(
                      child: _searchController.text.isEmpty
                          ? const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.search, size: 64, color: Color(0xFF2C5F66)),
                                  SizedBox(height: 16),
                                  Text(
                                    'Search for users by name, email, or username',
                                    style: TextStyle(
                                      color: Color(0xFF2C5F66),
                                      fontSize: 16,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : _isSearching
                              ? const Center(child: CircularProgressIndicator())
                              : _searchResults.isEmpty
                                  ? const Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.people_outline, size: 64, color: Color(0xFF2C5F66)),
                                          SizedBox(height: 16),
                                          Text(
                                            'No users found\nTry a different search term',
                                            style: TextStyle(
                                              color: Color(0xFF2C5F66),
                                              fontSize: 16,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                    )
                                  : ListView(
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: 16),
                                          child: Text(
                                            'Found ${_searchResults.length} user${_searchResults.length == 1 ? '' : 's'}',
                                            style: TextStyle(
                                              color: const Color(0xFF2C5F66).withOpacity(0.7),
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        ..._searchResults.map(_buildUserSearchResult).toList(),
                                      ],
                                    ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((_) {
      // Clear search when dialog is closed
      _searchController.clear();
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
    });
  }

  // ... (Keep all the existing methods for post creation: _pickImage, _pickVideo, _createTextPost, etc.)

void _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );
      
      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
          _selectedVideo = null;
          _videoController?.dispose();
          _videoController = null;
        });
        _showPostDialog('image');
      }
    } catch (e) {
      _showErrorSnackbar('Failed to pick image: $e');
    }
  }

  void _pickVideo() async {
    try {
      final XFile? video = await _imagePicker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 2),
      );
      
      if (video != null) {
        setState(() {
          _selectedVideo = File(video.path);
          _selectedImage = null;
          _videoController = VideoPlayerController.file(_selectedVideo!)
            ..initialize().then((_) {
              setState(() {});
            });
        });
        _showPostDialog('video');
      }
    } catch (e) {
      _showErrorSnackbar('Failed to pick video: $e');
    }
  }

  void _createTextPost() {
    _textController.clear();
    _showPostDialog('text');
  }

  void _showPostDialog(String type) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            type == 'text' ? 'Create Text Post' : 
            type == 'image' ? 'Create Image Post' : 'Create Video Post',
            style: const TextStyle(color: Color(0xFF2C5F66)),
          ),
          content: type == 'text' ? _buildTextPostContent() : 
                  type == 'image' ? _buildImagePostContent() : _buildVideoPostContent(),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _clearSelection();
              },
              child: const Text('Cancel', style: TextStyle(color: Color(0xFF2C5F66))),
            ),
            TextButton(
              onPressed: () => _savePost(type),
              child: const Text('Post', style: TextStyle(color: Color(0xFF2C5F66))),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTextPostContent() {
    return TextField(
      controller: _textController,
      maxLines: 5,
      decoration: const InputDecoration(
        hintText: 'What\'s on your mind?',
        border: OutlineInputBorder(),
      ),
    );
  }

  Widget _buildImagePostContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _selectedImage != null
            ? Image.file(_selectedImage!, height: 200, fit: BoxFit.cover)
            : const Text('No image selected'),
        const SizedBox(height: 16),
        TextField(
          controller: _textController,
          decoration: const InputDecoration(
            hintText: 'Add a caption...',
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  Widget _buildVideoPostContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_selectedVideo != null && _videoController != null && _videoController!.value.isInitialized)
          AspectRatio(
            aspectRatio: _videoController!.value.aspectRatio,
            child: VideoPlayer(_videoController!),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _textController,
          decoration: const InputDecoration(
            hintText: 'Add a caption...',
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  void _savePost(String type) {
    if (type == 'text' && _textController.text.trim().isEmpty) {
      _showErrorSnackbar('Please enter some text');
      return;
    }

    final newPost = {
      'type': type,
      'content': type == 'text' ? _textController.text.trim() : 
                 type == 'image' ? _selectedImage?.path : _selectedVideo?.path,
      'caption': _textController.text.trim(),
      'timestamp': DateTime.now(),
    };

    setState(() {
      _localPosts.insert(0, newPost);
    });

    _saveLocalPosts();
    _clearSelection();
    Navigator.of(context).pop();
    _showSuccessSnackbar('Post created successfully!');
  }

  void _saveLocalPosts() {
    // Implement local storage saving
  }

  void _clearSelection() {
    setState(() {
      _selectedImage = null;
      _selectedVideo = null;
      _videoController?.dispose();
      _videoController = null;
      _textController.clear();
    });
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showSuccessSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF7DBCC3),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Color(0xFF2C5F66),
            size: 28,
          ),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        title: const Text(
          'Profile',
          style: TextStyle(
            color: Color(0xFF2C5F66),
            fontWeight: FontWeight.w600,
            fontSize: 24,
          ),
        ),
        centerTitle: true,
        actions: [
          // Search Button
          IconButton(
            onPressed: _showSearchDialog,
            icon: const Icon(
              Icons.search,
              color: Color(0xFF2C5F66),
              size: 28,
            ),
          ),
        ],
      ),
      body: _currentUser != null
          ? StreamBuilder<DocumentSnapshot>(
              stream: _firestore
                  .collection('users')
                  .doc(_currentUser!.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error loading profile',
                      style: TextStyle(
                        color: const Color(0xFF2C5F66),
                        fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                      ),
                    ),
                  );
                }

                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                var userData = snapshot.data!.data() as Map<String, dynamic>?;
                String displayName = _currentUser!.displayName ??
                    _currentUser!.email!.split('@')[0];
                String? profileImageUrl = _currentUser!.photoURL;

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Profile Header
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // Profile Picture
                            CircleAvatar(
                              radius: MediaQuery.of(context).size.width > 600 ? 60 : 50,
                              backgroundColor: const Color(0xFF7DBCC3),
                              backgroundImage: profileImageUrl != null
                                  ? NetworkImage(profileImageUrl)
                                  : null,
                              child: profileImageUrl == null
                                  ? Icon(
                                      Icons.person,
                                      size: MediaQuery.of(context).size.width > 600 ? 50 : 40,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            
                            // Name
                            Text(
                              displayName,
                              style: TextStyle(
                                fontSize: MediaQuery.of(context).size.width > 600 ? 28 : 24,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2C5F66),
                              ),
                            ),
                            const SizedBox(height: 8),
                            
                            // Email
                            Text(
                              _currentUser!.email ?? 'No email',
                              style: TextStyle(
                                fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
                                color: const Color(0xFF2C5F66).withOpacity(0.7),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 16),
                            
                            // Follow Stats
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildStatCount(
                                  count: _following.length,
                                  label: 'Following',
                                ),
                                _buildStatCount(
                                  count: (userData?['followers']?.length ?? 0) as int,
                                  label: 'Followers',
                                ),
                                _buildStatCount(
                                  count: _localPosts.length,
                                  label: 'Posts',
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            
                            // Action Buttons
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _buildActionButton(
                                  icon: Icons.edit,
                                  label: 'Edit Profile',
                                  onTap: () {
                                    // Add edit profile functionality
                                  },
                                ),
                                const SizedBox(width: 16),
                                _buildActionButton(
                                  icon: Icons.add,
                                  label: 'Create Post',
                                  onTap: _showPostOptions,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Posts Section
                      if (_localPosts.isNotEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'My Posts',
                                    style: TextStyle(
                                      fontSize: MediaQuery.of(context).size.width > 600 ? 20 : 18,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF2C5F66),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${_localPosts.length} posts',
                                    style: TextStyle(
                                      fontSize: MediaQuery.of(context).size.width > 600 ? 14 : 12,
                                      color: const Color(0xFF2C5F66).withOpacity(0.7),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              ..._localPosts.map((post) => _buildPostItem(post)).toList(),
                            ],
                          ),
                        ),
                      
                      const SizedBox(height: 24),
                      
                      // Statistics Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Statistics',
                              style: TextStyle(
                                fontSize: MediaQuery.of(context).size.width > 600 ? 20 : 18,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2C5F66),
                              ),
                            ),
                            const SizedBox(height: 16),
                            
                            // Diary Entries Count
                            FutureBuilder<QuerySnapshot>(
                              future: _firestore
                                  .collection('users')
                                  .doc(_currentUser!.uid)
                                  .collection('diary_entries')
                                  .get(),
                              builder: (context, snapshot) {
                                int entriesCount = snapshot.hasData ? snapshot.data!.docs.length : 0;
                                
                                return _buildStatItem(
                                  icon: Icons.book,
                                  label: 'Diary Entries',
                                  value: entriesCount.toString(),
                                );
                              },
                            ),
                            
                            const SizedBox(height: 12),
                            
                            // Following Count
                            _buildStatItem(
                              icon: Icons.people,
                              label: 'Following',
                              value: _following.length.toString(),
                            ),
                            
                            const SizedBox(height: 12),
                            
                            // Followers Count
                            _buildStatItem(
                              icon: Icons.people_outline,
                              label: 'Followers',
                              value: (userData?['followers']?.length ?? 0).toString(),
                            ),
                            
                            const SizedBox(height: 12),
                            
                            // Local Posts Count
                            _buildStatItem(
                              icon: Icons.post_add,
                              label: 'Local Posts',
                              value: _localPosts.length.toString(),
                            ),
                            
                            const SizedBox(height: 12),
                            
                            // Gallery Items Count
                            FutureBuilder<QuerySnapshot>(
                              future: _firestore
                                  .collection('users')
                                  .doc(_currentUser!.uid)
                                  .collection('gallery_items')
                                  .get(),
                              builder: (context, snapshot) {
                                int galleryCount = snapshot.hasData ? snapshot.data!.docs.length : 0;
                                
                                return _buildStatItem(
                                  icon: Icons.photo,
                                  label: 'Gallery Items',
                                  value: galleryCount.toString(),
                                );
                              },
                            ),
                            
                            const SizedBox(height: 12),
                            
                            // Member Since
                            _buildStatItem(
                              icon: Icons.calendar_today,
                              label: 'Member Since',
                              value: _currentUser!.metadata.creationTime != null
                                  ? '${_currentUser!.metadata.creationTime!.year}'
                                  : 'Unknown',
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                
                      
                      const SizedBox(height: 32),
                    ],
                  ),
                );
              },
            )
          : Center(
              child: Text(
                'Please login to view profile',
                style: TextStyle(
                  color: const Color(0xFF2C5F66),
                  fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showPostOptions,
        backgroundColor: const Color(0xFF2C5F66),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildStatCount({required int count, required String label}) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2C5F66),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: const Color(0xFF2C5F66).withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildPostItem(Map<String, dynamic> post) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Post header
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFF7DBCC3),
                child: Icon(
                  Icons.person,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _currentUser?.displayName ?? _currentUser?.email?.split('@')[0] ?? 'User',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2C5F66),
                      ),
                    ),
                    Text(
                      _formatDate(post['timestamp']),
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF2C5F66).withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          // Post content
          if (post['type'] == 'text')
            Text(
              post['content'],
              style: const TextStyle(
                color: Color(0xFF2C5F66),
                fontSize: 14,
              ),
            )
          else if (post['type'] == 'image' && post['content'] != null)
            Column(
              children: [
                if (post['caption'] != null && post['caption'].isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      post['caption'],
                      style: const TextStyle(
                        color: Color(0xFF2C5F66),
                        fontSize: 14,
                      ),
                    ),
                  ),
                Image.file(File(post['content']), height: 200, fit: BoxFit.cover),
              ],
            )
          else if (post['type'] == 'video' && post['content'] != null)
            Column(
              children: [
                if (post['caption'] != null && post['caption'].isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      post['caption'],
                      style: const TextStyle(
                        color: Color(0xFF2C5F66),
                        fontSize: 14,
                      ),
                    ),
                  ),
                Container(
                  height: 200,
                  color: Colors.black12,
                  child: const Center(
                    child: Icon(Icons.play_circle_filled, size: 50, color: Color(0xFF2C5F66)),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  void _showPostOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Create Post',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2C5F66),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildPostOption(
                    icon: Icons.text_fields,
                    label: 'Text',
                    onTap: () {
                      Navigator.pop(context);
                      _createTextPost();
                    },
                  ),
                  _buildPostOption(
                    icon: Icons.photo,
                    label: 'Photo',
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage();
                    },
                  ),
                  _buildPostOption(
                    icon: Icons.videocam,
                    label: 'Video',
                    onTap: () {
                      Navigator.pop(context);
                      _pickVideo();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPostOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFF7DBCC3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: Colors.white, size: 30),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF2C5F66),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF2C5F66),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          color: const Color(0xFF2C5F66),
          size: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
              color: const Color(0xFF2C5F66),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
            color: const Color(0xFF2C5F66),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildSettingItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              icon,
              color: const Color(0xFF2C5F66),
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
                  color: const Color(0xFF2C5F66),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              color: const Color(0xFF2C5F66),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}

// Updated OtherUserProfileScreen class with posts functionality
class OtherUserProfileScreen extends StatefulWidget {
  final String userId;
  final String userName;

  const OtherUserProfileScreen({
    super.key,
    required this.userId,
    required this.userName,
  });

  @override
  State<OtherUserProfileScreen> createState() => _OtherUserProfileScreenState();
}

class _OtherUserProfileScreenState extends State<OtherUserProfileScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  Map<String, dynamic>? _userData;
  bool _isFollowing = false;
  bool _isLoading = true;
  
  // New state variables for posts
  List<Map<String, dynamic>> _userPosts = [];
  bool _loadingPosts = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _checkIfFollowing();
    _loadUserPosts();
  }

  Future<void> _loadUserData() async {
    try {
      final userDoc = await _firestore.collection('users').doc(widget.userId).get();
      if (userDoc.exists) {
        setState(() {
          _userData = userDoc.data() as Map<String, dynamic>;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showErrorSnackbar('Error loading user data: $e');
    }
  }

  Future<void> _checkIfFollowing() async {
    if (_currentUser != null) {
      final currentUserDoc = await _firestore.collection('users').doc(_currentUser!.uid).get();
      if (currentUserDoc.exists) {
        final currentUserData = currentUserDoc.data() as Map<String, dynamic>;
        final following = List<String>.from(currentUserData['following'] ?? []);
        setState(() {
          _isFollowing = following.contains(widget.userId);
        });
      }
    }
  }

  // NEW METHOD: Load user posts from Firestore
  Future<void> _loadUserPosts() async {
    try {
      print('Loading posts for user: ${widget.userId}');
      
      final postsSnapshot = await _firestore
          .collection('users')
          .doc(widget.userId)
          .collection('posts')
          .orderBy('timestamp', descending: true)
          .get();

      print('Found ${postsSnapshot.docs.length} posts');
      
      List<Map<String, dynamic>> posts = [];
      
      for (final doc in postsSnapshot.docs) {
        final postData = doc.data();
        print('Post data: $postData');
        
        posts.add({
          'id': doc.id,
          'type': postData['type'] ?? 'text',
          'content': postData['content'] ?? '',
          'caption': postData['caption'] ?? '',
          'timestamp': postData['timestamp'] != null 
              ? (postData['timestamp'] as Timestamp).toDate()
              : DateTime.now(),
          'imageUrl': postData['imageUrl'],
          'videoUrl': postData['videoUrl'],
        });
      }

      setState(() {
        _userPosts = posts;
        _loadingPosts = false;
      });
      
    } catch (e) {
      print('Error loading posts: $e');
      setState(() {
        _loadingPosts = false;
      });
      _showErrorSnackbar('Error loading posts: $e');
    }
  }

  // NEW METHOD: Build post item widget
  Widget _buildPostItem(Map<String, dynamic> post) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Post header with user info
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFF7DBCC3),
                backgroundImage: _userData?['photoURL'] != null
                    ? NetworkImage(_userData!['photoURL'])
                    : null,
                child: _userData?['photoURL'] == null
                    ? const Icon(Icons.person, color: Colors.white, size: 20)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _userData?['displayName'] ?? widget.userName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2C5F66),
                      ),
                    ),
                    Text(
                      _formatDate(post['timestamp']),
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF2C5F66).withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          // Post content based on type
          if (post['type'] == 'text')
            Text(
              post['content'],
              style: const TextStyle(
                color: Color(0xFF2C5F66),
                fontSize: 14,
              ),
            )
          else if (post['type'] == 'image')
            Column(
              children: [
                if (post['caption'] != null && post['caption'].isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      post['caption'],
                      style: const TextStyle(
                        color: Color(0xFF2C5F66),
                        fontSize: 14,
                      ),
                    ),
                  ),
                // Display image from URL
                if (post['imageUrl'] != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      post['imageUrl'],
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          height: 200,
                          decoration: BoxDecoration(
                            color: const Color(0xFF7DBCC3).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded / 
                                    loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 200,
                          decoration: BoxDecoration(
                            color: const Color(0xFF7DBCC3).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.error, color: Color(0xFF2C5F66)),
                              SizedBox(height: 8),
                              Text(
                                'Failed to load image',
                                style: TextStyle(color: Color(0xFF2C5F66)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  )
                else
                  Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7DBCC3).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Icon(Icons.photo, size: 50, color: Color(0xFF2C5F66)),
                    ),
                  ),
              ],
            )
          else if (post['type'] == 'video')
            Column(
              children: [
                if (post['caption'] != null && post['caption'].isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      post['caption'],
                      style: const TextStyle(
                        color: Color(0xFF2C5F66),
                        fontSize: 14,
                      ),
                    ),
                  ),
                Container(
                  height: 200,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(Icons.play_circle_filled, size: 50, color: Color(0xFF2C5F66)),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _followUser() async {
    try {
      final currentUserId = _currentUser!.uid;
      
      // Add to current user's following list
      await _firestore.collection('users').doc(currentUserId).update({
        'following': FieldValue.arrayUnion([widget.userId])
      });

      // Add to target user's followers list
      await _firestore.collection('users').doc(widget.userId).update({
        'followers': FieldValue.arrayUnion([currentUserId])
      });

      setState(() {
        _isFollowing = true;
      });

      _showSuccessSnackbar('You are now following ${widget.userName}');
    } catch (e) {
      _showErrorSnackbar('Error following user: $e');
    }
  }

  Future<void> _unfollowUser() async {
    try {
      final currentUserId = _currentUser!.uid;
      
      // Remove from current user's following list
      await _firestore.collection('users').doc(currentUserId).update({
        'following': FieldValue.arrayRemove([widget.userId])
      });

      // Remove from target user's followers list
      await _firestore.collection('users').doc(widget.userId).update({
        'followers': FieldValue.arrayRemove([currentUserId])
      });

      setState(() {
        _isFollowing = false;
      });

      _showSuccessSnackbar('You unfollowed ${widget.userName}');
    } catch (e) {
      _showErrorSnackbar('Error unfollowing user: $e');
    }
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showSuccessSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF7DBCC3),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Color(0xFF2C5F66),
            size: 28,
          ),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        title: Text(
          widget.userName,
          style: const TextStyle(
            color: Color(0xFF2C5F66),
            fontWeight: FontWeight.w600,
            fontSize: 24,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _userData == null
              ? Center(
                  child: Text(
                    'User not found',
                    style: TextStyle(
                      color: const Color(0xFF2C5F66),
                      fontSize: 18,
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // User Profile Header
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // Profile Picture
                            CircleAvatar(
                              radius: 50,
                              backgroundColor: const Color(0xFF7DBCC3),
                              backgroundImage: _userData!['photoURL'] != null
                                  ? NetworkImage(_userData!['photoURL'])
                                  : null,
                              child: _userData!['photoURL'] == null
                                  ? const Icon(
                                      Icons.person,
                                      size: 40,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            
                            // Name
                            Text(
                              _userData!['displayName'] ?? widget.userName,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2C5F66),
                              ),
                            ),
                            const SizedBox(height: 8),
                            
                            // Email
                            Text(
                              _userData!['email'] ?? 'No email',
                              style: TextStyle(
                                fontSize: 14,
                                color: const Color(0xFF2C5F66).withOpacity(0.7),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 16),
                            
                            // Follow Stats
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildStatCount(
                                  count: (_userData!['following']?.length ?? 0) as int,
                                  label: 'Following',
                                ),
                                _buildStatCount(
                                  count: (_userData!['followers']?.length ?? 0) as int,
                                  label: 'Followers',
                                ),
                                _buildStatCount(
                                  count: _userPosts.length, // Updated to use actual posts count
                                  label: 'Posts',
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            
                            // Follow/Unfollow Button
                            if (_currentUser != null && _currentUser!.uid != widget.userId)
                              _isFollowing
                                  ? OutlinedButton(
                                      onPressed: _unfollowUser,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF2C5F66),
                                        side: const BorderSide(color: Color(0xFF2C5F66)),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                      ),
                                      child: const Text('Unfollow'),
                                    )
                                  : ElevatedButton(
                                      onPressed: _followUser,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2C5F66),
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                      ),
                                      child: const Text('Follow'),
                                    ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // User Bio (if available)
                      if (_userData!['bio'] != null && _userData!['bio'].isNotEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'About',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF2C5F66),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _userData!['bio'],
                                style: const TextStyle(
                                  color: Color(0xFF2C5F66),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      
                      const SizedBox(height: 24),
                      
                      // User Posts Section
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'Posts',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF2C5F66),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${_userPosts.length} posts',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: const Color(0xFF2C5F66).withOpacity(0.7),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            
                            if (_loadingPosts)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(32),
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else if (_userPosts.isEmpty)
                              const Center(
                                child: Column(
                                  children: [
                                    Icon(Icons.post_add, size: 64, color: Color(0xFF2C5F66)),
                                    SizedBox(height: 16),
                                    Text(
                                      'No posts yet',
                                      style: TextStyle(
                                        color: Color(0xFF2C5F66),
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Column(
                                children: _userPosts.map(_buildPostItem).toList(),
                              ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }

  Widget _buildStatCount({required int count, required String label}) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2C5F66),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: const Color(0xFF2C5F66).withOpacity(0.7),
          ),
        ),
      ],
    );
  }
}