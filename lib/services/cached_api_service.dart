import 'dart:async';
import 'package:get_storage/get_storage.dart';
import 'api_service.dart';

/// Cache entry with expiration
class CacheEntry {
  final dynamic data;
  final DateTime expiresAt;

  CacheEntry(this.data, Duration ttl)
      : expiresAt = DateTime.now().add(ttl);

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Enhanced API Service with intelligent caching
/// This service wraps ApiService and adds caching to minimize API calls
/// and eliminate Firestore costs
class CachedApiService {
  static final CachedApiService _instance = CachedApiService._internal();
  factory CachedApiService() => _instance;
  CachedApiService._internal();

  final ApiService _apiService = ApiService();
  final GetStorage _storage = GetStorage();

  // In-memory cache for fast access
  final Map<String, CacheEntry> _memoryCache = {};

  /// Get data from API with caching
  /// 
  /// [endpoint] - API endpoint path
  /// [parser] - Function to parse response data
  /// [ttl] - Time-to-live for cache (default: 5 minutes)
  /// [useMemoryCache] - Use in-memory cache (default: true)
  /// [useDiskCache] - Use disk cache (default: false, for static data)
  /// [forceRefresh] - Force refresh ignoring cache (default: false)
  Future<T> getWithCache<T>(
    String endpoint,
    T Function(dynamic) parser, {
    Duration ttl = const Duration(minutes: 5),
    bool useMemoryCache = true,
    bool useDiskCache = false,
    bool forceRefresh = false,
  }) async {
    final cacheKey = endpoint;

    // Check memory cache first (unless force refresh)
    if (!forceRefresh && useMemoryCache) {
      final cached = _memoryCache[cacheKey];
      if (cached != null && !cached.isExpired) {
        print('[CACHE HIT] Memory cache: $endpoint');
        return cached.data as T;
      }
    }

    // Check disk cache for static data (unless force refresh)
    if (!forceRefresh && useDiskCache) {
      final diskCached = _storage.read(cacheKey);
      if (diskCached != null) {
        final expiresAt = DateTime.parse(diskCached['expiresAt']);
        if (DateTime.now().isBefore(expiresAt)) {
          print('[CACHE HIT] Disk cache: $endpoint');
          final data = parser(diskCached['data']);
          // Also update memory cache
          if (useMemoryCache) {
            _memoryCache[cacheKey] = CacheEntry(data, ttl);
          }
          return data;
        }
      }
    }

    // Fetch from API
    print('[CACHE MISS] Fetching from API: $endpoint');
    try {
      final response = await _apiService.get(endpoint);
      
      if (response.success && response.data != null) {
        final parsedData = parser(response.data);

        // Store in memory cache
        if (useMemoryCache) {
          _memoryCache[cacheKey] = CacheEntry(parsedData, ttl);
        }

        // Store in disk cache if enabled
        if (useDiskCache) {
          await _storage.write(cacheKey, {
            'data': response.data,
            'expiresAt': DateTime.now().add(ttl).toIso8601String(),
          });
        }

        return parsedData;
      } else {
        throw Exception('API request failed: ${response.message}');
      }
    } catch (e) {
      print('[ERROR] CachedApiService: $e');
      
      // Try to return stale cache if available (better than nothing)
      if (useMemoryCache) {
        final staleCache = _memoryCache[cacheKey];
        if (staleCache != null) {
          print('[FALLBACK] Using stale cache: $endpoint');
          return staleCache.data as T;
        }
      }
      
      rethrow;
    }
  }

  /// Invalidate cache for specific endpoint or pattern
  void invalidateCache(String pattern) {
    final keysToRemove = <String>[];
    
    // Invalidate memory cache
    for (final key in _memoryCache.keys) {
      if (_matchesPattern(key, pattern)) {
        keysToRemove.add(key);
      }
    }
    
    for (final key in keysToRemove) {
      _memoryCache.remove(key);
      _storage.remove(key);
      print('[CACHE] Invalidated: $key');
    }
  }

  /// Invalidate all caches
  void invalidateAllCache() {
    _memoryCache.clear();
    _storage.erase();
    print('[CACHE] All caches invalidated');
  }

  /// Check if pattern matches key (supports wildcards)
  bool _matchesPattern(String key, String pattern) {
    if (pattern == '*') return true;
    if (pattern.endsWith('*')) {
      return key.startsWith(pattern.substring(0, pattern.length - 1));
    }
    return key == pattern;
  }

  /// Get cache statistics
  Map<String, dynamic> getCacheStats() {
    final memoryEntries = _memoryCache.length;
    final expiredMemoryEntries = _memoryCache.values
        .where((entry) => entry.isExpired)
        .length;
    
    return {
      'memoryEntries': memoryEntries,
      'expiredMemoryEntries': expiredMemoryEntries,
      'validMemoryEntries': memoryEntries - expiredMemoryEntries,
    };
  }

  /// Clear expired entries from memory cache
  void clearExpiredEntries() {
    final keysToRemove = _memoryCache.entries
        .where((entry) => entry.value.isExpired)
        .map((entry) => entry.key)
        .toList();
    
    for (final key in keysToRemove) {
      _memoryCache.remove(key);
    }
    
    if (keysToRemove.isNotEmpty) {
      print('[CACHE] Cleared ${keysToRemove.length} expired entries');
    }
  }
}

/// Smart polling service for data that needs periodic updates
/// Only polls when screen/view is active
class SmartPollingService {
  final Map<String, Timer> _activePollers = {};
  final Map<String, Function()> _pollingTasks = {};

  /// Start polling for a specific data type
  /// [key] - Unique identifier for this poller (e.g., 'user_points', 'rankings')
  /// [task] - Function to execute on each poll
  /// [interval] - Polling interval
  void startPolling(String key, Function() task, Duration interval) {
    // Cancel existing poller if any
    stopPolling(key);
    
    _pollingTasks[key] = task;
    
    // Execute immediately
    task();
    
    // Then poll periodically
    _activePollers[key] = Timer.periodic(interval, (_) {
      task();
    });
    
    print('[POLLING] Started polling for: $key (interval: ${interval.inSeconds}s)');
  }

  /// Stop polling for a specific data type
  void stopPolling(String key) {
    _activePollers[key]?.cancel();
    _activePollers.remove(key);
    _pollingTasks.remove(key);
    print('[POLLING] Stopped polling for: $key');
  }

  /// Stop all polling
  void stopAllPolling() {
    for (final timer in _activePollers.values) {
      timer.cancel();
    }
    _activePollers.clear();
    _pollingTasks.clear();
    print('[POLLING] Stopped all polling');
  }

  /// Manually trigger a poll (for pull-to-refresh)
  void triggerPoll(String key) {
    final task = _pollingTasks[key];
    if (task != null) {
      task();
    }
  }
}


