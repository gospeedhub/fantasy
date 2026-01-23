/**
 * Application Configuration
 * Centralized configuration management for the backend
 */

class AppConfig {
  constructor() {
    this.loadEnvironmentVariables();
  }

  /**
   * Load and validate environment variables
   */
  loadEnvironmentVariables() {
    // Server configuration
    this.port = process.env.PORT || 5001;
    this.nodeEnv = process.env.NODE_ENV || 'development';
    
    // Base URL configuration
    console.log('🔧 AppConfig: Loading environment variables...');
    console.log('🔧 AppConfig: APP_BASE_URL from env:', process.env.APP_BASE_URL);
    this.appBaseUrl = process.env.APP_BASE_URL;
    console.log('🔧 AppConfig: Final appBaseUrl:', this.appBaseUrl);
    
    // Firebase configuration
    this.firebaseProjectId = process.env.FIREBASE_PROJECT_ID;
    this.googleApplicationCredentials = process.env.GOOGLE_APPLICATION_CREDENTIALS;
    
    // API configuration
    this.premierLeagueApiKey = process.env.PREMIER_LEAGUE_API_KEY;
    this.premierLeagueApiBaseUrl = process.env.PREMIER_LEAGUE_API_BASE_URL || 'https://api.football-data.org/v4';
    
    // Security configuration
    this.jwtSecret = process.env.JWT_SECRET || 'default-jwt-secret';
    this.rateLimitWindowMs = parseInt(process.env.RATE_LIMIT_WINDOW_MS) || 300000; // 5 minutes (reduced for testing)
    this.rateLimitMaxRequests = parseInt(process.env.RATE_LIMIT_MAX_REQUESTS) || 500; // increased for testing
    
    // CORS configuration
    this.allowedOrigins = process.env.ALLOWED_ORIGINS?.split(',') || [
      'http://localhost:3000',
      'http://localhost:5001',
      'https://*.ngrok.io',
      'https://*.ngrok-free.app',
      '*'
    ];
    
    this.validateConfiguration();
  }

  /**
   * Validate required configuration
   */
  validateConfiguration() {
    const required = [
      'firebaseProjectId',
      'googleApplicationCredentials'
    ];

    const missing = required.filter(key => !this[key]);
    
    if (missing.length > 0) {
      console.warn(`⚠️ Missing required environment variables: ${missing.join(', ')}`);
      console.warn('Some features may not work correctly without these variables.');
    }
  }

  /**
   * Get the base URL for the application
   * @returns {string} Base URL
   */
  getBaseUrl() {
    return this.appBaseUrl;
  }

  /**
   * Get the API base URL
   * @returns {string} API base URL
   */
  getApiBaseUrl() {
    return `${this.appBaseUrl}/api`;
  }

  /**
   * Get the mock API base URL
   * @returns {string} Mock API base URL
   */
  getMockApiBaseUrl() {
    return `${this.appBaseUrl}/api/mock`;
  }

  /**
   * Get the mock images API URL
   * @returns {string} Mock images API URL
   */
  getMockImagesApiUrl() {
    return `${this.appBaseUrl}/api/mock/images`;
  }

  /**
   * Get the static files URL
   * @returns {string} Static files URL
   */
  getStaticFilesUrl() {
    return `${this.appBaseUrl}/static`;
  }

  /**
   * Convert relative image URL to full URL
   * @param {string} imageUrl - Relative image URL
   * @returns {string} Full image URL
   */
  convertToFullImageUrl(imageUrl) {
    console.log('🖼️ AppConfig: Converting image URL:', imageUrl);
    console.log('🖼️ AppConfig: Current appBaseUrl:', this.appBaseUrl);
    
    if (!imageUrl) return '';
    
    if (imageUrl.startsWith('http')) {
      console.log('🖼️ AppConfig: Already a full URL, returning as is');
      return imageUrl;
    }
    
    if (imageUrl.startsWith('images/')) {
      const parts = imageUrl.split('/');
      if (parts.length >= 3) {
        const type = parts[1]; // 'badges' or 'players'
        const filename = parts[2]; // filename
        const fullUrl = `${this.getMockImagesApiUrl()}/${type}/${filename}`;
        console.log('🖼️ AppConfig: Converted to:', fullUrl);
        return fullUrl;
      }
      const fallbackUrl = `${this.getStaticFilesUrl()}/${imageUrl}`;
      console.log('🖼️ AppConfig: Using fallback URL:', fallbackUrl);
      return fallbackUrl;
    }
    
    if (imageUrl.startsWith('/static/')) {
      const staticUrl = `${this.getBaseUrl()}${imageUrl}`;
      console.log('🖼️ AppConfig: Using static URL:', staticUrl);
      return staticUrl;
    }
    
    console.log('🖼️ AppConfig: Returning original URL:', imageUrl);
    return imageUrl;
  }

  /**
   * Check if running in development mode
   * @returns {boolean} True if development mode
   */
  isDevelopment() {
    return this.nodeEnv === 'development';
  }

  /**
   * Check if running in production mode
   * @returns {boolean} True if production mode
   */
  isProduction() {
    return this.nodeEnv === 'production';
  }

  /**
   * Get CORS configuration
   * @returns {object} CORS configuration
   */
  getCorsConfig() {
    return {
      origin: this.isDevelopment() 
        ? true 
        : this.allowedOrigins,
      credentials: true,
      methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With', 'user-id']
    };
  }

  /**
   * Get rate limiting configuration
   * @returns {object} Rate limiting configuration
   */
  getRateLimitConfig() {
    return {
      windowMs: this.rateLimitWindowMs,
      max: this.rateLimitMaxRequests,
      message: 'Too many requests from this IP, please try again later.'
    };
  }

  /**
   * Log current configuration (without sensitive data)
   */
  logConfiguration() {
    console.log('🔧 Application Configuration:');
    console.log(`   Environment: ${this.nodeEnv}`);
    console.log(`   Port: ${this.port}`);
    console.log(`   Base URL: ${this.appBaseUrl}`);
    console.log(`   API Base URL: ${this.getApiBaseUrl()}`);
    console.log(`   Mock API Base URL: ${this.getMockApiBaseUrl()}`);
    console.log(`   Mock Images API URL: ${this.getMockImagesApiUrl()}`);
    console.log(`   Static Files URL: ${this.getStaticFilesUrl()}`);
    console.log(`   Firebase Project ID: ${this.firebaseProjectId ? '[SUCCESS] Set' : '[ERROR] Missing'}`);
    console.log(`   Google Credentials: ${this.googleApplicationCredentials ? '[SUCCESS] Set' : '[ERROR] Missing'}`);
    console.log(`   Premier League API Key: ${this.premierLeagueApiKey ? '[SUCCESS] Set' : '[ERROR] Missing'}`);
  }
}

// Create singleton instance
const appConfig = new AppConfig();

module.exports = appConfig;
