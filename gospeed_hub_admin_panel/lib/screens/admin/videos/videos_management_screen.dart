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
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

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

  // Search and Filter State
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedSource = 'All'; // 'All', 'YouTube', 'Uploaded'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadVideos();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadVideos({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final tutorials = await _videoService.getAllTutorialVideos();
      final ads = await _videoService.getAllAdVideos();
      if (mounted) {
        setState(() {
          _tutorialVideos = tutorials;
          _adVideos = ads;
        });
      }
    } catch (e) {
      AdminErrorHandler.handleError(e, context: 'load videos');
    } finally {
      if (mounted && !silent) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[50],
      child: Column(
        children: [
          _buildHeader(context),
          _buildFilterBar(context),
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

  Widget _buildFilterBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search videos...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All', 'YouTube', 'Uploaded'].map((source) {
                  final isSelected = _selectedSource == source;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(source),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          _selectedSource = source;
                        });
                      },
                      selectedColor: AppTheme.accentColor.withOpacity(0.2),
                      checkmarkColor: AppTheme.accentColor,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? AppTheme.accentColor
                            : Colors.grey[700],
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                      backgroundColor: Colors.grey[100],
                    ),
                  );
                }).toList(),
              ),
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
        labelStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        tabs: const [
          Tab(text: 'Tutorial Videos'),
          Tab(text: 'Ad Videos'),
        ],
      ),
    );
  }

  List<VideoModel> _getFilteredVideos(List<VideoModel> videos) {
    return videos.where((v) {
      final matchesSearch =
          v.title.toLowerCase().contains(_searchQuery) ||
          v.description.toLowerCase().contains(_searchQuery);

      bool matchesSource = true;
      if (_selectedSource == 'YouTube') {
        matchesSource = v.isYouTubeVideo;
      } else if (_selectedSource == 'Uploaded') {
        matchesSource = !v.isYouTubeVideo;
      }

      return matchesSearch && matchesSource;
    }).toList();
  }

  Widget _buildTutorialVideosTab(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final filtered = _getFilteredVideos(_tutorialVideos);

    if (filtered.isEmpty) {
      return _buildEmptyState(
        _searchQuery.isNotEmpty || _selectedSource != 'All'
            ? 'No videos match your filters'
            : 'No tutorial videos uploaded yet',
        Icons.video_library_outlined,
      );
    }

    return GridView.builder(
      padding: Responsive.responsivePadding(
        context,
      ).copyWith(left: 24, right: 24),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: Responsive.isDesktop(context)
            ? 4
            : (Responsive.isTablet(context) ? 2 : 1),
        childAspectRatio: 0.7,
        crossAxisSpacing: 24,
        mainAxisSpacing: 24,
      ),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        return _VideoGridItem(
          key: ValueKey(filtered[index].id),
          video: filtered[index],
          type: VideoType.tutorial,
          onToggleActive: () => _toggleVideoActive(filtered[index]),
          onPreview: () => _showVideoPreview(context, filtered[index]),
          onDelete: () => _deleteVideo(filtered[index]),
        );
      },
    );
  }

  Widget _buildAdVideosTab(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final filtered = _getFilteredVideos(_adVideos);

    if (filtered.isEmpty) {
      return _buildEmptyState(
        _searchQuery.isNotEmpty || _selectedSource != 'All'
            ? 'No videos match your filters'
            : 'No ad videos uploaded yet',
        Icons.ads_click,
      );
    }

    return GridView.builder(
      padding: Responsive.responsivePadding(
        context,
      ).copyWith(left: 24, right: 24),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: Responsive.isDesktop(context)
            ? 4
            : (Responsive.isTablet(context) ? 2 : 1),
        childAspectRatio: 0.7,
        crossAxisSpacing: 24,
        mainAxisSpacing: 24,
      ),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        return _VideoGridItem(
          key: ValueKey(filtered[index].id),
          video: filtered[index],
          type: VideoType.ad,
          onToggleActive: () => _toggleVideoActive(filtered[index]),
          onPreview: () => _showVideoPreview(context, filtered[index]),
          onDelete: () => _deleteVideo(filtered[index]),
        );
      },
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(color: Colors.grey[600], fontSize: 16),
          ),
        ],
      ),
    );
  }

  void _showVideoPreview(BuildContext context, VideoModel video) {
    showDialog(
      context: context,
      builder: (context) => _VideoPlayerDialog(video: video),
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
    double uploadProgress = 0.0;
    bool isUploading = false;
    bool isYouTubeVideo = false;
    double startTime = 0.0;
    double endTime = 0.0;
    double lastStartTime = 0.0;
    double lastEndTime = 0.0;
    double totalDuration = 0.0;
    double currentPosition = 0.0;
    VideoPlayerController? previewController;
    YoutubePlayerController? ytPreviewController;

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
          content: SingleChildScrollView(
            child: SizedBox(
              width:
                  MediaQuery.of(context).size.width *
                  0.5, // Slightly decreased width
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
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
                        borderSide: BorderSide(
                          color: AppTheme.accentColor,
                          width: 2,
                        ),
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
                        borderSide: BorderSide(
                          color: AppTheme.accentColor,
                          width: 2,
                        ),
                      ),
                    ),
                    maxLines: 2,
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
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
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
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: RadioListTile<bool>(
                          title: const Text(
                            'File Upload',
                            style: TextStyle(color: Colors.black87),
                          ),
                          value: false,
                          groupValue: isYouTubeVideo,
                          activeColor: AppTheme.accentColor,
                          onChanged: isUploading
                              ? null
                              : (value) {
                                  setDialogState(() {
                                    isYouTubeVideo = false;
                                    youtubeUrlController.clear();
                                    selectedVideoFile = null;
                                    previewController?.dispose();
                                    previewController = null;
                                    ytPreviewController?.close();
                                    ytPreviewController = null;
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
                          value: true,
                          groupValue: isYouTubeVideo,
                          activeColor: AppTheme.accentColor,
                          onChanged: isUploading
                              ? null
                              : (value) {
                                  setDialogState(() {
                                    isYouTubeVideo = true;
                                    youtubeUrlController.clear();
                                    selectedVideoFile = null;
                                    previewController?.dispose();
                                    previewController = null;
                                    ytPreviewController?.close();
                                    ytPreviewController = null;
                                  });
                                },
                        ),
                      ),
                    ],
                  ),
                  if (isYouTubeVideo) ...[
                    TextField(
                      controller: youtubeUrlController,
                      style: const TextStyle(color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'YouTube Video URL *',
                        labelStyle: const TextStyle(color: Colors.black87),
                        hintText: 'Paste link here...',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                      ),
                      onChanged: (value) {
                        setDialogState(() {
                          if (value.isNotEmpty && _isValidYouTubeUrl(value)) {
                            final videoId = VideoModel(
                              id: '',
                              title: '',
                              description: '',
                              videoUrl: value,
                              type: VideoType.tutorial,
                              sourceType: VideoSourceType.youtube,
                              isActive: true,
                              createdAt: DateTime.now(),
                              updatedAt: DateTime.now(),
                            ).youtubeVideoId;

                            if (videoId != null) {
                              if (ytPreviewController == null) {
                                ytPreviewController =
                                    YoutubePlayerController.fromVideoId(
                                      videoId: videoId,
                                      autoPlay: false,
                                      params: YoutubePlayerParams(
                                        showControls: true,
                                        showVideoAnnotations: false,
                                        mute: false,
                                        origin:
                                            Uri.base.origin.contains(
                                                  'localhost',
                                                ) ||
                                                Uri.base.origin.contains(
                                                  '127.0.0.1',
                                                )
                                            ? null
                                            : Uri.base.origin,
                                      ),
                                    );
                              } else {
                                ytPreviewController!.loadVideoById(
                                  videoId: videoId,
                                );
                              }
                            }
                          } else {
                            ytPreviewController?.close();
                            ytPreviewController = null;
                          }
                        });
                      },
                    ),
                    if (ytPreviewController != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Video Review',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: YoutubePlayer(
                                  controller: ytPreviewController!,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ] else ...[
                    Center(
                      child: Column(
                        children: [
                          ElevatedButton.icon(
                            onPressed: isUploading
                                ? null
                                : () async {
                                    final picked = await _imagePicker.pickVideo(
                                      source: ImageSource.gallery,
                                    );
                                    if (picked != null) {
                                      final controller =
                                          VideoPlayerController.networkUrl(
                                            Uri.parse(picked.path),
                                          );
                                      await controller.initialize();

                                      // Setup playback range listener
                                      controller.addListener(() {
                                        if (controller.value.isPlaying) {
                                          setDialogState(() {
                                            currentPosition =
                                                controller
                                                    .value
                                                    .position
                                                    .inMilliseconds /
                                                1000.0;
                                          });

                                          // Enforce Pause at End with Millisecond Precision
                                          final endMs = (endTime * 1000)
                                              .toInt();
                                          if (controller
                                                  .value
                                                  .position
                                                  .inMilliseconds >=
                                              endMs) {
                                            controller.pause();
                                            controller.seekTo(
                                              Duration(milliseconds: endMs),
                                            );
                                          }
                                        }
                                      });

                                      setDialogState(() {
                                        selectedVideoFile = picked;
                                        previewController?.dispose();
                                        previewController = controller;
                                        totalDuration = controller
                                            .value
                                            .duration
                                            .inSeconds
                                            .toDouble();
                                        startTime = 0.0;
                                        endTime = totalDuration;
                                        lastStartTime = 0.0;
                                        lastEndTime = totalDuration;
                                      });
                                    }
                                  },
                            icon: const Icon(Icons.video_library),
                            label: Text(
                              selectedVideoFile == null
                                  ? 'Select Video File'
                                  : 'Change Video',
                            ),
                          ),
                          if (selectedVideoFile != null &&
                              previewController != null) ...[
                            const SizedBox(height: 16),
                            // Fixed-height container for stable layout
                            Container(
                              height: 350,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Center(
                                    child: AspectRatio(
                                      aspectRatio:
                                          previewController!.value.aspectRatio,
                                      child: VideoPlayer(previewController!),
                                    ),
                                  ),
                                  if (!isUploading)
                                    IconButton(
                                      iconSize: 50,
                                      icon: Icon(
                                        previewController!.value.isPlaying
                                            ? Icons.pause_circle_filled
                                            : Icons.play_circle_filled,
                                        color: Colors.white.withOpacity(0.8),
                                      ),
                                      onPressed: () async {
                                        if (previewController!
                                            .value
                                            .isPlaying) {
                                          await previewController!.pause();
                                        } else {
                                          // If at terminal end, restart from trim start
                                          final currentMs = previewController!
                                              .value
                                              .position
                                              .inMilliseconds;
                                          final endMs = (endTime * 1000)
                                              .toInt();
                                          if (currentMs >= endMs - 100) {
                                            // Await seek to ensure it completes before we try to play
                                            await previewController!.seekTo(
                                              Duration(
                                                milliseconds: (startTime * 1000)
                                                    .toInt(),
                                              ),
                                            );
                                          }
                                          await previewController!.play();
                                        }
                                        setDialogState(() {});
                                      },
                                    ),
                                ],
                              ),
                            ),
                            if (!isUploading) ...[
                              const SizedBox(height: 16),
                              // Formatting helper
                              Builder(
                                builder: (context) {
                                  String formatDuration(double seconds) {
                                    final duration = Duration(
                                      milliseconds: (seconds * 1000).toInt(),
                                    );
                                    final minutes = duration.inMinutes;
                                    final remainingSeconds =
                                        duration.inSeconds % 60;
                                    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
                                  }

                                  return Column(
                                    children: [
                                      LayoutBuilder(
                                        builder: (context, constraints) {
                                          // RangeSlider track has a default side padding of 24.0 for the thumb radius
                                          const double horizontalPadding = 24.0;
                                          final double trackWidth =
                                              constraints.maxWidth -
                                              (2 * horizontalPadding);
                                          double safeProgress =
                                              totalDuration > 0
                                              ? (currentPosition /
                                                    totalDuration)
                                              : 0;
                                          final double markerLeft =
                                              horizontalPadding +
                                              (safeProgress * trackWidth);

                                          return Stack(
                                            children: [
                                              RangeSlider(
                                                values: RangeValues(
                                                  startTime,
                                                  endTime,
                                                ),
                                                min: 0,
                                                max: totalDuration,
                                                activeColor:
                                                    AppTheme.accentColor,
                                                inactiveColor: Colors.grey[200],
                                                divisions: totalDuration > 0
                                                    ? (totalDuration * 10)
                                                          .toInt()
                                                    : 1,
                                                onChangeStart: (_) {
                                                  previewController?.pause();
                                                },
                                                onChangeEnd: (values) {
                                                  previewController?.seekTo(
                                                    Duration(
                                                      milliseconds:
                                                          (values.start * 1000)
                                                              .toInt(),
                                                    ),
                                                  );
                                                },
                                                onChanged: (values) =>
                                                    setDialogState(() {
                                                      if (values.start !=
                                                          lastStartTime) {
                                                        previewController!.seekTo(
                                                          Duration(
                                                            milliseconds:
                                                                (values.start *
                                                                        1000)
                                                                    .toInt(),
                                                          ),
                                                        );
                                                      } else if (values.end !=
                                                          lastEndTime) {
                                                        previewController!.seekTo(
                                                          Duration(
                                                            milliseconds:
                                                                (values.end *
                                                                        1000)
                                                                    .toInt(),
                                                          ),
                                                        );
                                                      }
                                                      startTime = values.start;
                                                      endTime = values.end;
                                                      lastStartTime = startTime;
                                                      lastEndTime = endTime;
                                                    }),
                                              ),
                                              if (currentPosition > 0)
                                                Positioned(
                                                  left: markerLeft - 1.5,
                                                  top: 0,
                                                  bottom: 0,
                                                  child: IgnorePointer(
                                                    child: Center(
                                                      child: Container(
                                                        width: 3,
                                                        height: 24,
                                                        decoration: BoxDecoration(
                                                          color: Colors.red,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                1.5,
                                                              ),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: Colors
                                                                  .black
                                                                  .withOpacity(
                                                                    0.4,
                                                                  ),
                                                              blurRadius: 3,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          );
                                        },
                                      ),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Start: ${formatDuration(startTime)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            'Current: ${formatDuration(currentPosition)}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.accentColor,
                                            ),
                                          ),
                                          Text(
                                            'End: ${formatDuration(endTime)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (isUploading) ...[
                    const SizedBox(height: 16),
                    LinearProgressIndicator(
                      value: uploadProgress == 0.0 && isYouTubeVideo
                          ? null
                          : uploadProgress,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(
                        uploadProgress == 1.0
                            ? Colors.green
                            : AppTheme.accentColor,
                      ),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      uploadProgress == 1.0
                          ? (isYouTubeVideo
                                ? 'Saved Successfully!'
                                : 'Upload Complete!')
                          : (isYouTubeVideo
                                ? (uploadProgress > 0
                                      ? 'Processing Link... ${(uploadProgress * 100).toStringAsFixed(0)}%'
                                      : 'Saving Video Details...')
                                : 'Uploading: ${(uploadProgress * 100).toStringAsFixed(0)}%'),
                      style: TextStyle(
                        color: uploadProgress == 1.0
                            ? Colors.green
                            : Colors.black87,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isUploading
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed:
                  isUploading ||
                      titleController.text.trim().isEmpty ||
                      descriptionController.text.trim().isEmpty ||
                      (isYouTubeVideo &&
                          !_isValidYouTubeUrl(youtubeUrlController.text)) ||
                      (!isYouTubeVideo && selectedVideoFile == null)
                  ? null
                  : () async {
                      setDialogState(() => isUploading = true);
                      try {
                        String videoUrl;
                        VideoSourceType sourceType;
                        if (isYouTubeVideo) {
                          setDialogState(() {
                            uploadProgress = 0.2;
                          });
                          videoUrl = youtubeUrlController.text.trim();
                          sourceType = VideoSourceType.youtube;
                          // Brief delay for "realistic" progression feel
                          await Future.delayed(
                            const Duration(milliseconds: 400),
                          );
                          setDialogState(() => uploadProgress = 0.6);
                        } else {
                          sourceType = VideoSourceType.uploaded;
                          final bytes = await selectedVideoFile!.readAsBytes();
                          final name =
                              'video_${DateTime.now().millisecondsSinceEpoch}.mp4';
                          final url = await _videoService.uploadVideoFile(
                            bytes,
                            name,
                            onProgress: (p) =>
                                setDialogState(() => uploadProgress = p),
                          );
                          if (url == null) throw Exception('Upload failed');
                          videoUrl = url;
                        }

                        final admin = AdminAuthService.to.currentAdmin.value;
                        VideoModel? result;
                        if (isAdVideo) {
                          result = await _videoService.createAdVideo(
                            title: titleController.text.trim(),
                            description: descriptionController.text.trim(),
                            videoUrl: videoUrl,
                            createdBy: admin?.userId ?? '',
                            skipDelaySeconds:
                                int.tryParse(skipDelayController.text) ?? 10,
                            priority:
                                int.tryParse(priorityController.text) ?? 0,
                            startTime: startTime,
                            endTime: endTime,
                            sourceType: sourceType,
                          );
                        } else {
                          result = await _videoService.createTutorialVideo(
                            title: titleController.text.trim(),
                            description: descriptionController.text.trim(),
                            videoUrl: videoUrl,
                            createdBy: admin?.userId ?? '',
                            startTime: startTime,
                            endTime: endTime,
                            sourceType: sourceType,
                          );
                        }

                        if (result != null) {
                          setDialogState(() => uploadProgress = 1.0);
                          await Future.delayed(
                            const Duration(milliseconds: 300),
                          ); // Show 100% green briefly
                          ToastService.showSuccess('Video added successfully');
                          _loadVideos(
                            silent: true,
                          ); // Start silent refresh before popping
                          Navigator.pop(dialogContext);
                        }
                      } catch (e) {
                        AdminErrorHandler.handleError(
                          e,
                          context: 'video upload',
                        );
                        setDialogState(() => isUploading = false);
                      }
                    },
              child: const Text('Upload'),
            ),
          ],
        ),
      ),
    ).then((_) {
      previewController?.dispose();
      ytPreviewController?.close();
    });
  }

  Future<void> _toggleVideoActive(VideoModel video) async {
    final success = await _videoService.toggleVideoActiveStatus(video);
    if (success) {
      _loadVideos(silent: true);
    }
  }

  Future<void> _deleteVideo(VideoModel video) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Delete Video',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w700),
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
        _loadVideos(silent: true);
      }
    }
  }
}

class YoutubePreviewWidget extends StatefulWidget {
  final String url;
  final Function(YoutubePlayerController) onControllerInit;
  final Function(double) onDurationInit;

  const YoutubePreviewWidget({
    super.key,
    required this.url,
    required this.onControllerInit,
    required this.onDurationInit,
  });

  @override
  State<YoutubePreviewWidget> createState() => _YoutubePreviewWidgetState();
}

class _YoutubePreviewWidgetState extends State<YoutubePreviewWidget> {
  late YoutubePlayerController _controller;

  @override
  void initState() {
    super.initState();
    final videoId = YoutubePlayerController.convertUrlToId(widget.url) ?? '';
    _controller = YoutubePlayerController(
      params: YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        mute: true,
        origin:
            Uri.base.origin.contains('localhost') ||
                Uri.base.origin.contains('127.0.0.1')
            ? null
            : Uri.base.origin,
      ),
    );
    widget.onControllerInit(_controller);
    _controller.cueVideoById(videoId: videoId);
    _initDuration();
  }

  Future<void> _initDuration() async {
    final duration = await _controller.duration;
    widget.onDurationInit(duration);
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: YoutubePlayer(controller: _controller),
    );
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }
}

class _VideoPlayerDialog extends StatefulWidget {
  final VideoModel video;

  const _VideoPlayerDialog({required this.video});

  @override
  State<_VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerDialogState extends State<_VideoPlayerDialog> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  YoutubePlayerController? _ytController;
  bool _isInit = false;
  bool _isPlayerReady = false;
  String? _ytVideoId;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    if (widget.video.isYouTubeVideo) {
      _ytVideoId = widget.video.youtubeVideoId;
      _ytController = YoutubePlayerController(
        params: YoutubePlayerParams(
          showControls: true,
          mute: false,
          origin:
              Uri.base.origin.contains('localhost') ||
                  Uri.base.origin.contains('127.0.0.1')
              ? null
              : Uri.base.origin,
        ),
      );

      // Listen for player state to hide thumbnail and loader
      _ytController!.listen((event) {
        if (event.playerState == PlayerState.playing ||
            event.playerState == PlayerState.paused) {
          if (mounted && !_isPlayerReady) {
            setState(() => _isPlayerReady = true);
          }
        }
      });

      _ytController!.loadVideoById(
        videoId: _ytVideoId ?? '',
        startSeconds: widget.video.startTime ?? 0,
        endSeconds: widget.video.endTime,
      );
      setState(() => _isInit = true);
    } else {
      _videoController = VideoPlayerController.networkUrl(
        Uri.parse(widget.video.videoUrl),
      );
      await _videoController!.initialize();

      _chewieController = ChewieController(
        videoPlayerController: _videoController!,
        autoPlay: true,
        looping: false,
        aspectRatio: _videoController!.value.aspectRatio,
        startAt: Duration(seconds: (widget.video.startTime ?? 0).toInt()),
      );

      if (widget.video.endTime != null) {
        _videoController!.addListener(() {
          final currentMs = _videoController!.value.position.inMilliseconds;
          final endMs = (widget.video.endTime! * 1000).toInt();
          if (currentMs >= endMs) {
            _videoController!.pause();
            // Seek back to end exactly to avoid frame spill
            _videoController!.seekTo(Duration(milliseconds: endMs));
          }
        });
      }

      setState(() => _isInit = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.grey[900],
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.video.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            // Player Area
            Flexible(
              child: Container(
                color: Colors.black,
                alignment: Alignment.center,
                child: _isInit
                    ? (widget.video.isYouTubeVideo
                          ? AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  // Thumbnail shown immediately
                                  if (_ytVideoId != null)
                                    Image.network(
                                      'https://img.youtube.com/vi/$_ytVideoId/hqdefault.jpg',
                                      fit: BoxFit.cover,
                                    ),
                                  // Player on top
                                  YoutubePlayer(controller: _ytController!),
                                  // Loader until ready
                                  if (!_isPlayerReady)
                                    Container(
                                      color: Colors.black45,
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          color: AppTheme.accentColor,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            )
                          : AspectRatio(
                              aspectRatio: _videoController!.value.aspectRatio,
                              child: Chewie(controller: _chewieController!),
                            ))
                    : const Padding(
                        padding: EdgeInsets.all(32.0),
                        child: CircularProgressIndicator(
                          color: AppTheme.accentColor,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _chewieController?.dispose();
    _ytController?.close();
    super.dispose();
  }
}

/// A responsive grid item for videos that handles hover-based preloading
class _VideoGridItem extends StatefulWidget {
  final VideoModel video;
  final VideoType type;
  final VoidCallback onToggleActive;
  final VoidCallback onPreview;
  final VoidCallback onDelete;

  const _VideoGridItem({
    super.key,
    required this.video,
    required this.type,
    required this.onToggleActive,
    required this.onPreview,
    required this.onDelete,
  });

  @override
  State<_VideoGridItem> createState() => _VideoGridItemState();
}

class _VideoGridItemState extends State<_VideoGridItem> {
  VideoPlayerController? _videoController;
  bool _isInit = false;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    // Auto-initialize player for uploaded videos to show thumbnail immediately
    if (!widget.video.isYouTubeVideo) {
      _initPlayer();
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _initPlayer() async {
    if (_isInit || widget.video.isYouTubeVideo) return;

    try {
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.video.videoUrl),
      );
      await controller.initialize();
      await controller.setVolume(0); // Ensure muted for preloading
      if (widget.video.startTime != null && widget.video.startTime! > 0) {
        await controller.seekTo(
          Duration(seconds: widget.video.startTime!.toInt()),
        );
      }
      if (mounted) {
        setState(() {
          _videoController = controller;
          _isInit = true;
        });
      }
    } catch (e) {
      debugPrint('Error init preloading player: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        setState(() => _isHovered = true);
        _initPlayer();
      },
      onExit: (_) {
        setState(() => _isHovered = false);
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[100], // Darker background to stand out from screen
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isHovered
                ? AppTheme.accentColor.withOpacity(0.5)
                : Colors.grey[200]!,
            width: _isHovered ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_isHovered ? 0.08 : 0.03),
              blurRadius: _isHovered ? 15 : 10,
              offset: Offset(0, _isHovered ? 6 : 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Header Section: Badges + Title
            Container(
              padding: const EdgeInsets.all(12),
              color:
                  Colors.white, // White header for contrast against grey card
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Source Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.black12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              widget.video.isYouTubeVideo
                                  ? Icons.play_circle_filled
                                  : Icons.upload_file,
                              color: widget.video.isYouTubeVideo
                                  ? Colors.red[700]
                                  : Colors.blue[700],
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              widget.video.isYouTubeVideo
                                  ? 'YOUTUBE'
                                  : 'UPLOAD',
                              style: TextStyle(
                                color: widget.video.isYouTubeVideo
                                    ? Colors.red[700]
                                    : Colors.blue[700],
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Status Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (widget.video.isActive
                                      ? Colors.green
                                      : Colors.grey)
                                  .withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color:
                                (widget.video.isActive
                                        ? Colors.green
                                        : Colors.grey)
                                    .withOpacity(0.2),
                          ),
                        ),
                        child: Text(
                          widget.video.isActive ? 'ACTIVE' : 'INACTIVE',
                          style: TextStyle(
                            color: widget.video.isActive
                                ? Colors.green[700]
                                : Colors.grey[700],
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.video.title,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.video.description,
                    style: TextStyle(color: Colors.grey[600], fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Colors.black12),

            // 2. Video Preview Area in Middle (Flexible Height)
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Base Media
                  if (!widget.video.isYouTubeVideo) ...[
                    if (_videoController != null)
                      FittedBox(
                        fit: BoxFit.cover,
                        clipBehavior: Clip.hardEdge,
                        child: SizedBox(
                          width: _videoController!.value.size.width,
                          height: _videoController!.value.size.height,
                          child: VideoPlayer(_videoController!),
                        ),
                      )
                    else
                      Container(
                        color: Colors.grey[100],
                        child: const Center(
                          child: Icon(
                            Icons.video_file_outlined,
                            size: 40,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                  ] else ...[
                    Image.network(
                      widget.video.computedThumbnailUrl ?? '',
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: Colors.grey[100],
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey[100],
                        child: const Icon(Icons.broken_image),
                      ),
                    ),
                  ],

                  // Loading Overlay
                  if (_isHovered && !widget.video.isYouTubeVideo && !_isInit)
                    Container(
                      color: Colors.black12,
                      child: const Center(
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),

                  // Unified Preview Play Button (Works on Click/Hover)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onPreview,
                      child: Container(
                        color: _isHovered ? Colors.black26 : Colors.transparent,
                        child: Center(
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white.withOpacity(
                              _isHovered ? 1.0 : 0.6,
                            ),
                            size: 48,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Colors.black12),

            // 3. Actions at Bottom (Reduced Padding)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.type == VideoType.ad) ...[
                    Row(
                      children: [
                        Icon(Icons.timer, size: 10, color: Colors.grey[500]),
                        const SizedBox(width: 4),
                        Text(
                          '${widget.video.skipDelaySeconds ?? 10}s delay',
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildGridActionIcon(
                        icon: widget.video.isActive
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: widget.video.isActive
                            ? Colors.amber[700]!
                            : Colors.green[700]!,
                        tooltip: widget.video.isActive
                            ? 'Deactivate'
                            : 'Activate',
                        onTap: widget.onToggleActive,
                      ),
                      const SizedBox(width: 24),
                      _buildGridActionIcon(
                        icon: Icons.delete_outline,
                        color: Colors.red[700]!,
                        tooltip: 'Delete',
                        onTap: widget.onDelete,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridActionIcon({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }
}
