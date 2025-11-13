import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:path_provider/path_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

class VideosAlbumsScreen extends StatefulWidget {
  const VideosAlbumsScreen({Key? key}) : super(key: key);

  @override
  State<VideosAlbumsScreen> createState() => _VideosAlbumsScreenState();
}

class _VideosAlbumsScreenState extends State<VideosAlbumsScreen> {
  Map<String, List<String>> albums = {};
  final TextEditingController _albumNameController = TextEditingController();
  bool _isLoading = true;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Add this method to get user-specific key
  String _getUserAlbumsKey() {
    final user = _auth.currentUser;
    if (user != null) {
      return 'video_albums_${user.uid}';
    }
    return 'video_albums_anonymous';
  }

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

  Future<void> _loadAlbums() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final albumsJson = prefs.getString(_getUserAlbumsKey());
      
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
      await prefs.setString(_getUserAlbumsKey(), json.encode(albums));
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
                  'The album "$albumName" and all its videos will be permanently deleted.',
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
    // Delete all video files in the album
    final videos = albums[albumName] ?? [];
    for (String videoPath in videos) {
      try {
        final file = File(videoPath);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        print('Error deleting video file: $e');
      }
    }

    setState(() {
      albums.remove(albumName);
    });
    _saveAlbums();
    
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
          videos: albums[albumName] ?? [],
          onVideosUpdated: (updatedVideos) async {
            setState(() {
              albums[albumName] = updatedVideos;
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
                            'Video Album',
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
                                      Icons.video_library_outlined,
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
                                return _buildAlbumCard(albumName);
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

  Widget _buildAlbumCard(String title) {
    final videos = albums[title] ?? [];
    final hasVideos = videos.isNotEmpty;
    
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
                  if (hasVideos)
                    Padding(
                      padding: const EdgeInsets.all(0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: VideoThumbnail(videoPath: videos.first),
                      ),
                    ),
                 
                  if (!hasVideos)
                    Center(
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D5078),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.play_circle_outline,
                          color: Colors.white,
                          size: 60,
                        ),
                      ),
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
                        '${videos.length}',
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
}

class VideoThumbnail extends StatefulWidget {
  final String videoPath;

  const VideoThumbnail({Key? key, required this.videoPath}) : super(key: key);

  @override
  State<VideoThumbnail> createState() => _VideoThumbnailState();
}

class _VideoThumbnailState extends State<VideoThumbnail> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initializeVideo() async {
    try {
      _controller = VideoPlayerController.file(File(widget.videoPath));
      await _controller!.initialize();
      await _controller!.seekTo(Duration.zero);
      if (mounted) {
        setState(() => _isInitialized = true);
      }
    } catch (e) {
      print('Error loading thumbnail: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized || _controller == null) {
      return Container(
        color: Colors.grey[300],
        child: const Center(
          child: CircularProgressIndicator(
            color: Color(0xFF0D5078),
            strokeWidth: 2,
          ),
        ),
      );
    }

    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: _controller!.value.size.width,
          height: _controller!.value.size.height,
          child: VideoPlayer(_controller!),
        ),
      ),
    );
  }
}

class AlbumDetailScreen extends StatefulWidget {
  final String albumName;
  final List<String> videos;
  final Function(List<String>) onVideosUpdated;
  final VoidCallback onAlbumDeleted;

  const AlbumDetailScreen({
    Key? key,
    required this.albumName,
    required this.videos,
    required this.onVideosUpdated,
    required this.onAlbumDeleted,
  }) : super(key: key);

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  late List<String> _videos;
  final ImagePicker _picker = ImagePicker();
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _videos = List.from(widget.videos);
  }

  Future<String> _saveVideoToLocalStorage(File videoFile) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final videosDir = Directory('${directory.path}/videos');
      if (!await videosDir.exists()) {
        await videosDir.create(recursive: true);
      }

      final fileName = '${DateTime.now().millisecondsSinceEpoch}.mp4';
      final savedPath = '${videosDir.path}/$fileName';
      
      await videoFile.copy(savedPath);
      return savedPath;
    } catch (e) {
      print('Error saving video: $e');
      rethrow;
    }
  }

  Future<void> _pickVideosFromPhone() async {
    try {
      final XFile? video = await _picker.pickVideo(
        source: ImageSource.gallery,
      );
      
      if (video == null) return;

      setState(() => _isUploading = true);

      String savedPath = await _saveVideoToLocalStorage(File(video.path));

      setState(() {
        _videos.add(savedPath);
        _isUploading = false;
      });
      widget.onVideosUpdated(_videos);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video added'),
            backgroundColor: Color(0xFF0D5078),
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

  void _showAddVideosDialog() {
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
                  'Add Video',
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
                    await _pickVideosFromPhone();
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
                  'The album "${widget.albumName}" and all its ${_videos.length} videos will be permanently deleted.',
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
                              onTap: _isUploading ? null : _showAddVideosDialog,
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
                    _videos.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 100),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.videocam_outlined,
                                    size: 80,
                                    color: const Color(0xFF2D4A4A).withOpacity(0.5),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'No videos yet',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF2D4A4A).withOpacity(0.7),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Tap the + button to add videos',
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
                            itemCount: _videos.length,
                            itemBuilder: (context, index) {
                              return _buildVideoCard(_videos[index], index);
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
                          Text('Adding video...', style: TextStyle(fontSize: 16)),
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

  Widget _buildVideoCard(String videoPath, int index) {
    return GestureDetector(
      onTap: () async {
        final updatedVideos = await Navigator.push<List<String>>(
          context,
          MaterialPageRoute(
            builder: (context) => VideoPlayerScreen(
              videos: _videos,
              initialIndex: index,
              onVideoDeleted: (deletedPath) async {
                try {
                  final file = File(deletedPath);
                  if (await file.exists()) {
                    await file.delete();
                  }
                } catch (e) {
                  print('Error deleting video file: $e');
                }
              },
            ),
          ),
        );

        if (updatedVideos != null) {
          setState(() => _videos = updatedVideos);
          widget.onVideosUpdated(_videos);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: VideoThumbnail(videoPath: videoPath),
              ),
            ),
          
          ],
        ),
      ),
    );
  }
}

class VideoPlayerScreen extends StatefulWidget {
  final List<String> videos;
  final int initialIndex;
  final Function(String) onVideoDeleted;

  const VideoPlayerScreen({
    Key? key,
    required this.videos,
    required this.initialIndex,
    required this.onVideoDeleted,
  }) : super(key: key);

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  late List<String> _videos;
  VideoPlayerController? _controller;
  bool _isInitializing = true;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _videos = List.from(widget.videos);
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _initializeVideo(_currentIndex);
  }

  @override
  void dispose() {
    _controller?.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _initializeVideo(int index) async {
    setState(() => _isInitializing = true);
    
    await _controller?.dispose();
    
    _controller = VideoPlayerController.file(File(_videos[index]));
    
    try {
      await _controller!.initialize();
      await _controller!.setLooping(true);
      await _controller!.setVolume(_isMuted ? 0.0 : 1.0);
      setState(() => _isInitializing = false);
      _controller!.play();
    } catch (e) {
      print('Error initializing video: $e');
      setState(() => _isInitializing = false);
    }
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
      _controller?.setVolume(_isMuted ? 0.0 : 1.0);
    });
  }

  void _seekBackward() {
    if (_controller != null && _controller!.value.isInitialized) {
      final currentPosition = _controller!.value.position;
      final newPosition = currentPosition - const Duration(seconds: 5);
      _controller!.seekTo(newPosition < Duration.zero ? Duration.zero : newPosition);
    }
  }

  void _seekForward() {
    if (_controller != null && _controller!.value.isInitialized) {
      final currentPosition = _controller!.value.position;
      final duration = _controller!.value.duration;
      final newPosition = currentPosition + const Duration(seconds: 5);
      _controller!.seekTo(newPosition > duration ? duration : newPosition);
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    
    if (hours > 0) {
      return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
    }
    return '${twoDigits(minutes)}:${twoDigits(seconds)}';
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
                  'Delete Video?',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D4A4A),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'This video will be permanently deleted.',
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
                        _deleteCurrentVideo();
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

  void _deleteCurrentVideo() async {
    if (_videos.isEmpty) return;

    String deletedPath = _videos[_currentIndex];
    await _controller?.dispose();

    setState(() {
      _videos.removeAt(_currentIndex);

      if (_videos.isEmpty) {
        widget.onVideoDeleted(deletedPath);
        Navigator.pop(context, _videos);
        return;
      }

      if (_currentIndex >= _videos.length) {
        _currentIndex = _videos.length - 1;
      }
    });

    await widget.onVideoDeleted(deletedPath);
    await _initializeVideo(_currentIndex);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Video deleted'),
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
        Navigator.pop(context, _videos);
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                itemCount: _videos.length,
                onPageChanged: (index) async {
                  setState(() => _currentIndex = index);
                  await _initializeVideo(index);
                },
                itemBuilder: (context, index) {
                  if (index != _currentIndex) {
                    return const Center(
                      child: Icon(Icons.videocam, color: Colors.white54, size: 80),
                    );
                  }

                  if (_isInitializing) {
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  }

                  if (_controller == null || !_controller!.value.isInitialized) {
                    return const Center(
                      child: Icon(Icons.error_outline, color: Colors.white, size: 50),
                    );
                  }

                  return Center(
                    child: AspectRatio(
                      aspectRatio: _controller!.value.aspectRatio,
                      child: VideoPlayer(_controller!),
                    ),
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
                        onPressed: () => Navigator.pop(context, _videos),
                      ),
                      Text(
                        '${_currentIndex + 1} / ${_videos.length}',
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
              if (_controller != null && _controller!.value.isInitialized)
                Positioned(
                  bottom: 20,
                  left: 20,
                  right: 20,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.replay_5, color: Colors.white, size: 32),
                              onPressed: _seekBackward,
                            ),
                            const SizedBox(width: 20),
                            IconButton(
                              icon: Icon(
                                _controller!.value.isPlaying ? Icons.pause : Icons.play_arrow,
                                color: Colors.white,
                                size: 40,
                              ),
                              onPressed: () {
                                setState(() {
                                  _controller!.value.isPlaying
                                      ? _controller!.pause()
                                      : _controller!.play();
                                });
                              },
                            ),
                            const SizedBox(width: 20),
                            IconButton(
                              icon: const Icon(Icons.forward_5, color: Colors.white, size: 32),
                              onPressed: _seekForward,
                            ),
                            const SizedBox(width: 20),
                            IconButton(
                              icon: Icon(
                                _isMuted ? Icons.volume_off : Icons.volume_up,
                                color: Colors.white,
                                size: 32,
                              ),
                              onPressed: _toggleMute,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(
                              _formatDuration(_controller!.value.position),
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: VideoProgressIndicator(
                                  _controller!,
                                  allowScrubbing: true,
                                  colors: const VideoProgressColors(
                                    playedColor: Color(0xFF7DBCC3),
                                    bufferedColor: Colors.white30,
                                    backgroundColor: Colors.white12,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              _formatDuration(_controller!.value.duration),
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                            ),
                          ],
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