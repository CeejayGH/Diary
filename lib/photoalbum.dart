import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

// PhotoStorage class that uses Firebase Auth for automatic account separation
class PhotoStorage {
  static Future<String> get _basePath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  // Use Firebase user ID for automatic account separation
  static Future<String> _getUserPath() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    
    if (user == null) {
      throw Exception('No user logged in');
    }
    
    final basePath = await _basePath;
    final userPath = '$basePath/user_${user.uid}';
    await Directory(userPath).create(recursive: true);
    return userPath;
  }

  static Future<String> saveImage(File imageFile) async {
    final userPath = await _getUserPath();
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final newPath = '$userPath/$fileName';
    
    await imageFile.copy(newPath);
    return newPath;
  }

  static Future<File> getImage(String filePath) async {
    return File(filePath);
  }

  static Future<void> deleteImage(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  static Future<bool> imageExists(String filePath) async {
    final file = File(filePath);
    return await file.exists();
  }
}

class PhotosAlbumsScreen extends StatefulWidget {
  const PhotosAlbumsScreen({Key? key}) : super(key: key);

  @override
  State<PhotosAlbumsScreen> createState() => _PhotosAlbumsScreenState();
}

class _PhotosAlbumsScreenState extends State<PhotosAlbumsScreen> {
  Map<String, List<String>> albums = {};
  final TextEditingController _albumNameController = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAlbums();
  }

  @override
  void dispose() {
    _albumNameController.dispose();
    super.dispose();
  }

  // Get user-specific key for SharedPreferences using Firebase UID
  String _getUserKey(String baseKey) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return baseKey;
    return '${user.uid}_$baseKey';
  }

  Future<void> _loadAlbums() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final albumsJson = prefs.getString(_getUserKey('albums'));
      
      if (albumsJson != null) {
        final Map<String, dynamic> decoded = json.decode(albumsJson);
        Map<String, List<String>> loadedAlbums = {};
        
        decoded.forEach((key, value) {
          loadedAlbums[key] = List<String>.from(value);
        });
        
        setState(() {
          albums = loadedAlbums;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading albums: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _saveAlbums() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_getUserKey('albums'), json.encode(albums));
    } catch (e) {
      print('Error saving albums: $e');
    }
  }

  void _showNewAlbumDialog() {
    _albumNameController.clear();
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFA8CFD1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'New Album',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D4A4A),
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _albumNameController,
                  style: const TextStyle(
                    color: Color(0xFF2D4A4A),
                    fontSize: 16,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Please Enter the album name',
                    hintStyle: TextStyle(
                      color: Color(0xFF2D4A4A).withOpacity(0.6),
                      fontSize: 16,
                    ),
                    enabledBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: Color(0xFF2D4A4A),
                        width: 2,
                      ),
                    ),
                    focusedBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: Color(0xFF2D4A4A),
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.red,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        if (_albumNameController.text.isNotEmpty) {
                          setState(() {
                            albums[_albumNameController.text] = [];
                          });
                          await _saveAlbums();
                          Navigator.pop(context);
                        }
                      },
                      child: const Text(
                        'Done',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDeleteAlbumDialog(String albumName) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFA8CFD1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.delete_forever,
                  size: 60,
                  color: Color(0xFF2D4A4A),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Delete Album?',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D4A4A),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'The album "$albumName" and all its photos will be permanently deleted.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Color(0xFF2D4A4A)),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.blue),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        _deleteAlbum(albumName);
                        Navigator.pop(context);
                      },
                      child: const Text(
                        'Delete',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _deleteAlbum(String albumName) async {
    // Delete all photos in the album from file system
    final photos = albums[albumName] ?? [];
    for (String filePath in photos) {
      await PhotoStorage.deleteImage(filePath);
    }

    setState(() {
      albums.remove(albumName);
    });
    await _saveAlbums();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Album "$albumName" deleted'),
        backgroundColor: const Color(0xFF0D5078),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _onAlbumTap(String albumName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AlbumDetailScreen(
          albumName: albumName,
          photos: albums[albumName] ?? [],
          onPhotosUpdated: (updatedPhotos) async {
            setState(() {
              albums[albumName] = updatedPhotos;
            });
            await _saveAlbums();
          },
          onAlbumDeleted: () {
            _deleteAlbum(albumName);
            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF7DBCC3),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF0D5078)),
              )
            : SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, size: 32, color: Color(0xFF2D4A4A)),
                        onPressed: () => Navigator.pop(context),
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Photo Album',
                            style: TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2D4A4A),
                            ),
                          ),
                          GestureDetector(
                            onTap: _showNewAlbumDialog,
                            child: Container(
                              width: 60,
                              height: 60,
                              decoration: const BoxDecoration(
                                color: Color(0xFF0D5078),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.add, color: Colors.white, size: 36),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),
                      albums.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 100),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.photo_album_outlined,
                                      size: 80,
                                      color: const Color(0xFF2D4A4A).withOpacity(0.5),
                                    ),
                                    const SizedBox(height: 20),
                                    Text(
                                      'No albums yet',
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF2D4A4A).withOpacity(0.7),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Tap the + button to create your first album',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: const Color(0xFF2D4A4A).withOpacity(0.6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 20,
                                crossAxisSpacing: 20,
                                childAspectRatio: 0.85,
                              ),
                              itemCount: albums.length,
                              itemBuilder: (context, index) {
                                String albumName = albums.keys.elementAt(index);
                                List<String> photos = albums[albumName] ?? [];
                                return _buildAlbumCard(albumName, photos);
                              },
                            ),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildAlbumCard(String title, List<String> photos) {
    bool hasPhotos = photos.isNotEmpty;
    
    return GestureDetector(
      onTap: () => _onAlbumTap(title),
      onLongPress: () => _showDeleteAlbumDialog(title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D4A4A),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.more_vert, color: Color(0xFF2D4A4A), size: 20),
                onPressed: () => _showDeleteAlbumDialog(title),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: 12,
                    top: 16,
                    bottom: 16,
                    child: Container(
                      width: 12,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D5078),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Center(
                    child: hasPhotos
                        ? FutureBuilder<bool>(
                            future: PhotoStorage.imageExists(photos[0]),
                            builder: (context, snapshot) {
                              if (snapshot.hasData && snapshot.data == true) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: FutureBuilder<File>(
                                    future: PhotoStorage.getImage(photos[0]),
                                    builder: (context, snapshot) {
                                      if (snapshot.hasData) {
                                        return Image.file(
                                          snapshot.data!,
                                          width: 140,
                                          height: 140,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) {
                                            return _buildEmptyAlbumIcon();
                                          },
                                        );
                                      } else {
                                        return _buildEmptyAlbumIcon();
                                      }
                                    },
                                  ),
                                );
                              } else {
                                return _buildEmptyAlbumIcon();
                              }
                            },
                          )
                        : _buildEmptyAlbumIcon(),
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${photos.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyAlbumIcon() {
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        color: const Color(0xFF0D5078),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: CustomPaint(
          size: const Size(60, 45),
          painter: MountainPainter(),
        ),
      ),
    );
  }
}

class AlbumDetailScreen extends StatefulWidget {
  final String albumName;
  final List<String> photos;
  final Function(List<String>) onPhotosUpdated;
  final VoidCallback onAlbumDeleted;

  const AlbumDetailScreen({
    Key? key,
    required this.albumName,
    required this.photos,
    required this.onPhotosUpdated,
    required this.onAlbumDeleted,
  }) : super(key: key);

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  late List<String> _photos;
  final ImagePicker _picker = ImagePicker();
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _photos = List.from(widget.photos);
  }

  Future<void> _pickImagesFromPhone() async {
    try {
      final List<XFile> images = await _picker.pickMultiImage(
        imageQuality: 80,
        maxWidth: 1920,
      );
      if (images.isEmpty) return;

      setState(() => _isUploading = true);

      List<String> imagePaths = [];
      
      for (var image in images) {
        try {
          String filePath = await PhotoStorage.saveImage(File(image.path));
          imagePaths.add(filePath);
        } catch (e) {
          print('Error processing image: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error saving image: $e')),
            );
          }
        }
      }

      setState(() {
        _photos.addAll(imagePaths);
        _isUploading = false;
      });
      widget.onPhotosUpdated(_photos);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${imagePaths.length} photo(s) added'),
            backgroundColor: const Color(0xFF0D5078),
          ),
        );
      }
    } catch (e) {
      setState(() => _isUploading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _showAddPhotosDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFA8CFD1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Add Photos',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D4A4A),
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(context);
                    await _pickImagesFromPhone();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: const Text(
                    'From Device',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.blue),
                  ),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.red),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Done',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.blue),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDeleteAlbumDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFA8CFD1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.delete_forever,
                  size: 60,
                  color: Color(0xFF2D4A4A),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Delete Album?',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D4A4A),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'The album "${widget.albumName}" and all its ${_photos.length} photos will be permanently deleted.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Color(0xFF2D4A4A)),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.blue),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onAlbumDeleted();
                      },
                      child: const Text(
                        'Delete',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF7DBCC3),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, size: 32, color: Color(0xFF2D4A4A)),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            widget.albumName,
                            style: const TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2D4A4A),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Color(0xFF2D4A4A), size: 32),
                              onPressed: _showDeleteAlbumDialog,
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: _isUploading ? null : _showAddPhotosDialog,
                              child: Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  color: _isUploading
                                      ? const Color(0xFF0D5078).withOpacity(0.5)
                                      : const Color(0xFF0D5078),
                                  shape: BoxShape.circle,
                                ),
                                child: _isUploading
                                    ? const Center(
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.add, color: Colors.white, size: 36),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 40),
                    _photos.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 100),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.photo_library_outlined,
                                    size: 80,
                                    color: const Color(0xFF2D4A4A).withOpacity(0.5),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'No photos yet',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF2D4A4A).withOpacity(0.7),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Tap the + button to add photos',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: const Color(0xFF2D4A4A).withOpacity(0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 16,
                              crossAxisSpacing: 16,
                              childAspectRatio: 1,
                            ),
                            itemCount: _photos.length,
                            itemBuilder: (context, index) {
                              return _buildPhotoCard(_photos[index], index);
                            },
                          ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
            if (_isUploading)
              Container(
                color: Colors.black.withOpacity(0.3),
                child: const Center(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Color(0xFF0D5078)),
                          SizedBox(height: 16),
                          Text('Adding photos...', style: TextStyle(fontSize: 16)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoCard(String imagePath, int index) {
    return GestureDetector(
      onTap: () async {
        final updatedPhotos = await Navigator.push<List<String>>(
          context,
          MaterialPageRoute(
            builder: (context) => PhotoViewScreen(
              photos: _photos,
              initialIndex: index,
              onPhotoDeleted: (deletedPath) {
                PhotoStorage.deleteImage(deletedPath);
              },
            ),
          ),
        );

        if (updatedPhotos != null) {
          setState(() => _photos = updatedPhotos);
          widget.onPhotosUpdated(_photos);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 12,
              top: 16,
              bottom: 16,
              child: Container(
                width: 12,
                decoration: BoxDecoration(
                  color: const Color(0xFF0D5078),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Center(
              child: FutureBuilder<bool>(
                future: PhotoStorage.imageExists(imagePath),
                builder: (context, snapshot) {
                  if (snapshot.hasData && snapshot.data == true) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: FutureBuilder<File>(
                        future: PhotoStorage.getImage(imagePath),
                        builder: (context, snapshot) {
                          if (snapshot.hasData) {
                            return Image.file(
                              snapshot.data!,
                              width: 140,
                              height: 140,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return const Center(
                                  child: Icon(Icons.error_outline, color: Colors.red, size: 40),
                                );
                              },
                            );
                          } else if (snapshot.hasError) {
                            return const Center(
                              child: Icon(Icons.error_outline, color: Colors.red, size: 40),
                            );
                          } else {
                            return const Center(
                              child: CircularProgressIndicator(color: Color(0xFF0D5078)),
                            );
                          }
                        },
                      ),
                    );
                  } else {
                    return const Center(
                      child: Icon(Icons.error_outline, color: Colors.red, size: 40),
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PhotoViewScreen extends StatefulWidget {
  final List<String> photos;
  final int initialIndex;
  final Function(String) onPhotoDeleted;

  const PhotoViewScreen({
    Key? key,
    required this.photos,
    required this.initialIndex,
    required this.onPhotoDeleted,
  }) : super(key: key);

  @override
  State<PhotoViewScreen> createState() => _PhotoViewScreenState();
}

class _PhotoViewScreenState extends State<PhotoViewScreen> {
  late PageController _pageController;
  late int _currentIndex;
  late List<String> _photos;

  @override
  void initState() {
    super.initState();
    _photos = List.from(widget.photos);
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _showDeleteConfirmation() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFA8CFD1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 60,
                  color: Color(0xFF2D4A4A),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Delete Photo?',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D4A4A),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'This photo will be permanently deleted.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Color(0xFF2D4A4A)),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.blue),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _deleteCurrentPhoto();
                      },
                      child: const Text(
                        'Delete',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _deleteCurrentPhoto() async {
    if (_photos.isEmpty) return;

    String deletedPath = _photos[_currentIndex];

    setState(() {
      _photos.removeAt(_currentIndex);

      if (_photos.isEmpty) {
        widget.onPhotoDeleted(deletedPath);
        Navigator.pop(context, _photos);
        return;
      }

      if (_currentIndex >= _photos.length) {
        _currentIndex = _photos.length - 1;
      }

      _pageController.jumpToPage(_currentIndex);
    });

    await widget.onPhotoDeleted(deletedPath);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo deleted'),
          duration: Duration(seconds: 2),
          backgroundColor: Color(0xFF0D5078),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, _photos);
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                itemCount: _photos.length,
                onPageChanged: (index) {
                  setState(() => _currentIndex = index);
                },
                itemBuilder: (context, index) {
                  return FutureBuilder<File>(
                    future: PhotoStorage.getImage(_photos[index]),
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        return Center(
                          child: InteractiveViewer(
                            minScale: 0.5,
                            maxScale: 4.0,
                            child: Image.file(
                              snapshot.data!,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return const Center(
                                  child: Icon(Icons.error_outline, color: Colors.white, size: 50),
                                );
                              },
                            ),
                          ),
                        );
                      } else if (snapshot.hasError) {
                        return const Center(
                          child: Icon(Icons.error_outline, color: Colors.white, size: 50),
                        );
                      } else {
                        return const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        );
                      }
                    },
                  );
                },
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white, size: 32),
                        onPressed: () => Navigator.pop(context, _photos),
                      ),
                      Text(
                        '${_currentIndex + 1} / ${_photos.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 32),
                        onPressed: _showDeleteConfirmation,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MountainPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final path = Path();
    
    path.moveTo(0, size.height);
    path.lineTo(size.width * 0.4, size.height * 0.3);
    path.lineTo(size.width * 0.55, size.height);
    path.close();

    path.moveTo(size.width * 0.35, size.height);
    path.lineTo(size.width * 0.7, size.height * 0.1);
    path.lineTo(size.width, size.height);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}