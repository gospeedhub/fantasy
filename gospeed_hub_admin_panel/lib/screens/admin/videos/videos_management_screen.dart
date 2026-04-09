import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../models/video_model.dart';
import '../../../services/video_service.dart';
import '../../../services/admin/admin_auth_service.dart';
import '../../../services/admin/admin_error_handler.dart';
import '../../../services/toast_service.dart';

/// Video management screen for admin
/// Allows uploading and managing tutorial and ad videos
class VideosManagementScreen extends StatefulWidget {
  const VideosManagementScreen({super.key});

  @override
  State<VideosManagementScreen> createState() => _VideosManagementScreenState();
}

class _VideosManagementScreenState extends State<VideosManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final VideoService _videoService = VideoService();
  final ImagePicker _imagePicker = ImagePicker();

  List<VideoModel> _tutorialVideos = [];
  List<VideoModel> _adVideos = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadVideos();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadVideos() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final tutorials = await _videoService.getAllTutorialVideos();
      final ads = await _videoService.getAllAdVideos();
      setState(() {
        _tutorialVideos = tutorials;
        _adVideos = ads;
      });
    } catch (e) {
      AdminErrorHandler.handleError(e, context: 'load videos');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[50],
      child: Column(
        children: [
          _buildHeader(context),
          _buildTabBar(context),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTutorialVideosTab(context),
                _buildAdVideosTab(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: Responsive.responsivePadding(context),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Video Management',
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => _showUploadDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Upload Video'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(BuildContext context) {
    return Container(
      color: Colors.white,
      child: TabBar(
        controller: _tabController,
        indicatorColor: AppTheme.accentColor,
        indicatorWeight: 3,
        labelColor: AppTheme.accentColor,
        unselectedLabelColor: Colors.grey[600],
        labelStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        tabs: const [
          Tab(text: 'Tutorial Videos'),
          Tab(text: 'Ad Videos'),
        ],
      ),
    );
  }

  Widget _buildTutorialVideosTab(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_tutorialVideos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.video_library_outlined, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No tutorial videos uploaded yet',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: Responsive.responsivePadding(context),
      itemCount: _tutorialVideos.length,
      itemBuilder: (context, index) {
        return _buildVideoCard(context, _tutorialVideos[index], VideoType.tutorial);
      },
    );
  }

  Widget _buildAdVideosTab(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_adVideos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.ads_click, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No ad videos uploaded yet',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: Responsive.responsivePadding(context),
      itemCount: _adVideos.length,
      itemBuilder: (context, index) {
        return _buildVideoCard(context, _adVideos[index], VideoType.ad);
      },
    );
  }

  Widget _buildVideoCard(BuildContext context, VideoModel video, VideoType type) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Video thumbnail or placeholder
          Container(
            width: double.infinity,
            height: 200,
            decoration: BoxDecoration(
              color: Colors.grey[200],
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: video.thumbnailUrl != null
                ? ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    child: Image.network(
                      video.thumbnailUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Icon(Icons.video_library, size: 48, color: Colors.grey),
                        );
                      },
                    ),
                  )
                : const Center(
                    child: Icon(Icons.video_library, size: 48, color: Colors.grey),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        video.title,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: video.isActive ? Colors.green : Colors.grey,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        video.isActive ? 'Active' : 'Inactive',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  video.description,
                  style: TextStyle(color: Colors.grey[700], fontSize: 14),
                ),
                if (type == VideoType.ad) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.timer, size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'Skip delay: ${video.skipDelaySeconds ?? 0}s',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      const SizedBox(width: 16),
                      Icon(Icons.star, size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'Priority: ${video.priority}',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _toggleVideoActive(video),
                      icon: Icon(video.isActive ? Icons.visibility_off : Icons.visibility),
                      label: Text(video.isActive ? 'Deactivate' : 'Activate'),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => _deleteVideo(video),
                      icon: const Icon(Icons.delete, color: Colors.red),
                      label: const Text('Delete', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Validates if a string is a valid YouTube URL
  bool _isValidYouTubeUrl(String url) {
    if (url.trim().isEmpty) return false;
    final regExp = RegExp(
      r'^(?:https?:\/\/)?(?:www\.|m\.|gaming\.)?(?:youtube(?:-nocookie)?\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?|shorts|live)\/|\S*?[?&]v=)|youtu\.be\/)([a-zA-Z0-9_-]{11})',
      caseSensitive: false,
    );

    return regExp.hasMatch(url.trim());
  }


  void _showUploadDialog(BuildContext context) {
    final isAdVideo = _tabController.index == 1;
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final skipDelayController = TextEditingController(text: '10');
    final priorityController = TextEditingController(text: '0');
    final youtubeUrlController = TextEditingController();
    XFile? selectedVideoFile;
    XFile? selectedThumbnailFile;
    double uploadProgress = 0.0;
    bool isUploading = false;
    bool isYouTubeVideo = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(
            'Upload ${isAdVideo ? 'Ad' : 'Tutorial'} Video',
            style: const TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: SizedBox(
            width: Responsive.isDesktop(context) ? 500 : double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                TextField(
                  controller: titleController,
                  style: const TextStyle(color: Colors.black87),
                  decoration: InputDecoration(
                    labelText: 'Title *',
                    labelStyle: const TextStyle(color: Colors.black87),
                    hintText: 'Enter video title',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                    ),
                  ),
                  onChanged: (value) {
                    setDialogState(() {});
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: descriptionController,
                  style: const TextStyle(color: Colors.black87),
                  decoration: InputDecoration(
                    labelText: 'Description *',
                    labelStyle: const TextStyle(color: Colors.black87),
                    hintText: 'Enter video description',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                    ),
                  ),
                  maxLines: 3,
                  onChanged: (value) {
                    setDialogState(() {});
                  },
                ),
                const SizedBox(height: 16),
                if (isAdVideo) ...[
                  TextField(
                    controller: skipDelayController,
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      labelText: 'Skip Delay (seconds)',
                      labelStyle: const TextStyle(color: Colors.black87),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: priorityController,
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      labelText: 'Priority (for random selection)',
                      labelStyle: const TextStyle(color: Colors.black87),
                      hintText: 'Higher = more likely to show',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 16),
                ],
                // Video source type selection
                Row(
                  children: [
                    Expanded(
                      child: RadioListTile<bool>(
                        title: const Text(
                          'Upload Video File',
                          style: TextStyle(color: Colors.black87),
                        ),
                        value: false,
                        groupValue: isYouTubeVideo,
                        activeColor: AppTheme.accentColor,
                        fillColor: MaterialStateProperty.resolveWith<Color>((states) {
                          if (states.contains(MaterialState.selected)) {
                            return AppTheme.accentColor;
                          }
                          return Colors.black;
                        }),
                        overlayColor: MaterialStateProperty.all(Colors.black12),
                        onChanged: isUploading ? null : (value) {
                          setDialogState(() {
                            isYouTubeVideo = false;
                            youtubeUrlController.clear();
                            selectedVideoFile = null;
                          });
                        },
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<bool>(
                        title: const Text(
                          'YouTube Link',
                          style: TextStyle(color: Colors.black87),
                        ),
                        fillColor: MaterialStateProperty.resolveWith<Color>((states) {
                          if (states.contains(MaterialState.selected)) {
                            return AppTheme.accentColor;
                          }
                          return Colors.black;
                        }),
                        overlayColor: MaterialStateProperty.all(Colors.black12),
                        value: true,
                        groupValue: isYouTubeVideo,
                        activeColor: AppTheme.accentColor,
                        onChanged: isUploading ? null : (value) {
                          setDialogState(() {
                            isYouTubeVideo = true;
                            selectedVideoFile = null;
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (isYouTubeVideo) ...[
                  TextField(
                    controller: youtubeUrlController,
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      labelText: 'YouTube Video URL or Link *',
                      labelStyle: const TextStyle(color: Colors.black87),
                      hintText: 'https://www.youtube.com/watch?v=... or https://youtu.be/...',
                      helperText: youtubeUrlController.text.isEmpty
                          ? 'Paste your YouTube video link here'
                          : (_isValidYouTubeUrl(youtubeUrlController.text)
                              ? 'Valid YouTube URL'
                              : 'Invalid YouTube URL format'),
                      helperStyle: TextStyle(
                        color: youtubeUrlController.text.isNotEmpty && !_isValidYouTubeUrl(youtubeUrlController.text)
                            ? Colors.red
                            : Colors.grey[600],
                      ),
                      helperMaxLines: 2,
                      errorText: youtubeUrlController.text.isNotEmpty && !_isValidYouTubeUrl(youtubeUrlController.text)
                          ? 'Invalid YouTube URL format'
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderSide: const BorderSide(color: Colors.red, width: 1),
                      ),
                      focusedErrorBorder: OutlineInputBorder(
                        borderSide: const BorderSide(color: Colors.red, width: 2),
                      ),
                    ),
                    onChanged: (value) {
                      setDialogState(() {});
                    },
                  ),
                ] else ...[
                  ElevatedButton.icon(
                    onPressed: isUploading
                        ? null
                        : () async {
                            final picked = await _imagePicker.pickVideo(
                              source: ImageSource.gallery,
                            );
                            if (picked != null) {
                              setDialogState(() {
                                selectedVideoFile = picked;
                              });
                            }
                          },
                    icon: const Icon(Icons.video_library),
                    label: Text(selectedVideoFile == null
                        ? 'Select Video File'
                        : 'Video Selected'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: isUploading
                        ? null
                        : () async {
                            final picked = await _imagePicker.pickImage(
                              source: ImageSource.gallery,
                            );
                            if (picked != null) {
                              setDialogState(() {
                                selectedThumbnailFile = picked;
                              });
                            }
                          },
                    icon: const Icon(Icons.image),
                    label: Text(selectedThumbnailFile == null
                        ? 'Select Thumbnail (Optional)'
                        : 'Thumbnail Selected'),
                  ),
                ],
                if (isUploading) ...[
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: uploadProgress),
                  const SizedBox(height: 8),
                  Text(
                    'Uploading: ${(uploadProgress * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(color: Colors.black87),
                  ),
                ],
              ],
            ),
          ),
          ),
          actions: [
            TextButton(
              onPressed: isUploading ? null : () => Navigator.pop(dialogContext),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.black87),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentColor,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey[300],
                disabledForegroundColor: Colors.grey[600],
              ),
              onPressed: isUploading ||
                      titleController.text.trim().isEmpty ||
                      descriptionController.text.trim().isEmpty ||
                      (!isYouTubeVideo && selectedVideoFile == null) ||
                      (isYouTubeVideo && (youtubeUrlController.text.trim().isEmpty || !_isValidYouTubeUrl(youtubeUrlController.text)))
                  ? null
                  : () async {
                      setDialogState(() {
                        isUploading = true;
                      });

                      try {
                        // Get current admin user
                        final authService = Get.find<AdminAuthService>();
                        final admin = authService.currentAdmin.value;
                        if (admin == null) {
                          throw Exception('Admin not authenticated');
                        }

                        String videoUrl;
                        String? thumbnailUrl;
                        VideoSourceType sourceType;

                        if (isYouTubeVideo) {
                          // Use YouTube link directly
                          videoUrl = youtubeUrlController.text.trim();
                          sourceType = VideoSourceType.youtube;
                          setDialogState(() {
                            uploadProgress = 1.0;
                          });
                        } else {
                          // Upload video file
                          sourceType = VideoSourceType.uploaded;
                          final videoFileName =
                              '${DateTime.now().millisecondsSinceEpoch}_${selectedVideoFile!.name}';
                          
                          // Read bytes for web-compatible upload
                          final videoBytes = await selectedVideoFile!.readAsBytes();
                          
                          final uploadedUrl = await _videoService.uploadVideoFile(
                            videoBytes,
                            videoFileName,
                            onProgress: (progress) {
                              setDialogState(() {
                                uploadProgress = progress * 0.8; // 80% for video
                              });
                            },
                          );

                          if (uploadedUrl == null) {
                            throw Exception('Failed to upload video');
                          }
                          videoUrl = uploadedUrl;

                          // Upload thumbnail if selected
                          if (selectedThumbnailFile != null) {
                            setDialogState(() {
                              uploadProgress = 0.9; // 90% after video, uploading thumbnail
                            });
                            final thumbnailFileName =
                                '${DateTime.now().millisecondsSinceEpoch}_thumb_${selectedThumbnailFile!.name}';
                            
                            // Read thumbnail bytes
                            final thumbnailBytes = await selectedThumbnailFile!.readAsBytes();
                            
                            thumbnailUrl = await _videoService.uploadThumbnail(
                              thumbnailBytes,
                              thumbnailFileName,
                            );
                          }

                          setDialogState(() {
                            uploadProgress = 1.0;
                          });
                        }

                        // Create video record
                        VideoModel? createdVideo;
                        if (isAdVideo) {
                          createdVideo = await _videoService.createAdVideo(
                            title: titleController.text,
                            description: descriptionController.text,
                            videoUrl: videoUrl,
                            thumbnailUrl: thumbnailUrl,
                            createdBy: admin.userId,
                            skipDelaySeconds:
                                int.tryParse(skipDelayController.text) ?? 10,
                            priority: int.tryParse(priorityController.text) ?? 0,
                            sourceType: sourceType,
                          );
                        } else {
                          createdVideo = await _videoService.createTutorialVideo(
                            title: titleController.text,
                            description: descriptionController.text,
                            videoUrl: videoUrl,
                            thumbnailUrl: thumbnailUrl,
                            createdBy: admin.userId,
                            sourceType: sourceType,
                          );
                        }

                        if (createdVideo != null) {
                          Navigator.pop(dialogContext);
                          ToastService.showSuccess(
                            isYouTubeVideo 
                              ? 'YouTube video added successfully!' 
                              : 'Video uploaded successfully!'
                          );
                          _loadVideos();
                        } else {
                          throw Exception('Failed to create video record');
                        }
                      } catch (e) {
                        AdminErrorHandler.handleError(e, context: isYouTubeVideo ? 'add video' : 'upload video');
                        setDialogState(() {
                          isUploading = false;
                          uploadProgress = 0.0;
                        });
                      }
                    },
              child: const Text('Upload'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleVideoActive(VideoModel video) async {
    final success = await _videoService.toggleVideoActiveStatus(video);
    if (success) {
      _loadVideos();
    }
  }

  Future<void> _deleteVideo(VideoModel video) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Delete Video',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Are you sure you want to delete "${video.title}"?',
          style: const TextStyle(color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.black87),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await _videoService.deleteVideo(video);
      if (success) {
        ToastService.showSuccess('Video deleted successfully');
        _loadVideos();
      }
    }
  }
}

