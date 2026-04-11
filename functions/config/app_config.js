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
    this.nodeEnv = process.env.NODE_ENV || "development";

    // Base URL configuration
    console.log("🔧 AppConfig: Loading environment variables...");
    console.log("🔧 AppConfig: APP_BASE_URL from env:", process.env.APP_BASE_URL);
    this.appBaseUrl = process.env.APP_BASE_URL;
    console.log("🔧 AppConfig: Final appBaseUrl:", this.appBaseUrl);

    // Firebase configuration
    this.firebaseProjectId = process.env.FIREBASE_PROJECT_ID || process.env.GCLOUD_PROJECT;
    this.googleApplicationCredentials = process.env.GOOGLE_APPLICATION_CREDENTIALS;

    // API configuration
    this.premierLeagueApiKey = process.env.PREMIER_LEAGUE_API_KEY;
    this.premierLeagueApiBaseUrl = process.env.PREMIER_LEAGUE_API_BASE_URL || "https://api.football-data.org/v4";

    // Security configuration
    this.jwtSecret = process.env.JWT_SECRET || "default-jwt-secret";
    this.rateLimitWindowMs = parseInt(process.env.RATE_LIMIT_WINDOW_MS) || 300000; // 5 minutes (reduced for testing)
    this.rateLimitMaxRequests = parseInt(process.env.RATE_LIMIT_MAX_REQUESTS) || 500; // increased for testing

    // CORS configuration
    this.allowedOrigins = process.env.ALLOWED_ORIGINS?.split(",") || [
      "http://localhost:3000",
      "http://localhost:5001",
      "https://*.ngrok.io",
      "https://*.ngrok-free.app",
      "*",
    ];

    // Season configuration
    this.currentSeasonYear = 2025;
    this.leagueId = 39; // Premier League

    // API-Football Global Constants
    this.apiRateLimitDelay = 2000; // 2 seconds between sequential requests
    this.apiStatusCacheTtl = 5 * 60 * 1000; // 5 minutes cache for account status
    this.apiDefaultDailyLimit = 100; // Safe fallback only

    this.validateConfiguration();
  }

  /**
   * Get the current season year (e.g., 2024)
   * @return {number} Season year
   */
  getCurrentSeasonYear() {
    return this.currentSeasonYear;
  }

  /**
   * Get the current season string (e.g., '2024/25')
   * @return {string} Season string
   */
  getCurrentSeasonString() {
    return `${this.currentSeasonYear}/${(this.currentSeasonYear + 1).toString().slice(-2)}`;
  }

  /**
   * Validate required configuration
   */
  validateConfiguration() {
    const required = [
      "firebaseProjectId",
      "googleApplicationCredentials",
    ];

    const missing = required.filter((key) => !this[key]);
    const isFunctionsAnalysis = process.env.FUNCTIONS_EMULATOR === "true" || process.env.FIREBASE_CONFIG;

    if (missing.length > 0 && !isFunctionsAnalysis) {
      console.warn(`⚠️ Missing required environment variables: ${missing.join(", ")}`);
      console.warn("Some features may not work correctly without these variables.");
    }
  }

  /**
   * Get the base URL for the application
   * @return {string} Base URL
   */
  getBaseUrl() {
    return process.env.APP_BASE_URL || this.appBaseUrl;
  }

  /**
   * Get the API base URL
   * @return {string} API base URL
   */
  getApiBaseUrl() {
    return `${this.appBaseUrl}/api`;
  }

  /**
   * Get the mock API base URL
   * @return {string} Mock API base URL
   */
  getMockApiBaseUrl() {
    return `${this.appBaseUrl}/api/mock`;
  }

  /**
   * Get the mock images API URL
   * @return {string} Mock images API URL
   */
  getMockImagesApiUrl() {
    return `${this.appBaseUrl}/api/mock/images`;
  }

  /**
   * Get the static files URL
   * @return {string} Static files URL
   */
  getStaticFilesUrl() {
    return `${this.appBaseUrl}/static`;
  }

  /**
   * Convert relative image URL to full URL
   * @param {string} imageUrl - Relative image URL
   * @return {string} Full image URL
   */
  convertToFullImageUrl(imageUrl) {
    if (!imageUrl) return "";

    if (imageUrl.startsWith("http")) {
      return imageUrl;
    }

    if (imageUrl.startsWith("images/")) {
      const parts = imageUrl.split("/");
      if (parts.length >= 3) {
        const type = parts[1]; // 'badges' or 'players'
        const filename = parts[2]; // filename
        return `${this.getMockImagesApiUrl()}/${type}/${filename}`;
      }
      return `${this.getStaticFilesUrl()}/${imageUrl}`;
    }

    if (imageUrl.startsWith("/static/")) {
      return `${this.getBaseUrl()}${imageUrl}`;
    }

    return imageUrl;
  }

  /**
   * Check if running in development mode
   * @return {boolean} True if development mode
   */
  isDevelopment() {
    return this.nodeEnv === "development";
  }

  /**
   * Check if running in production mode
   * @return {boolean} True if production mode
   */
  isProduction() {
    return this.nodeEnv === "production";
  }

  /**
   * Get CORS configuration
   * @return {object} CORS configuration
   */
  getCorsConfig() {
    // Re-check allowedOrigins in case env was loaded later
    const origins = process.env.ALLOWED_ORIGINS?.split(",") || this.allowedOrigins;

    return {
      origin: (this.isDevelopment() || origins.includes("*")) ?
        true :
        origins,
      credentials: true,
      methods: ["GET", "POST", "PUT", "DELETE", "OPTIONS"],
      allowedHeaders: ["Content-Type", "Authorization", "X-Requested-With", "user-id", "Accept"],
    };
  }

  /**
   * Get rate limiting configuration
   * @return {object} Rate limiting configuration
   */
  getRateLimitConfig() {
    return {
      windowMs: this.rateLimitWindowMs,
      max: this.rateLimitMaxRequests,
      message: "Too many requests from this IP, please try again later.",
    };
  }

  /**
   * Log current configuration (without sensitive data)
   */
  logConfiguration() {
    console.log("🔧 Application Configuration:");
    console.log(`   Environment: ${this.nodeEnv}`);
    console.log(`   Port: ${this.port}`);
    console.log(`   Base URL: ${this.appBaseUrl}`);
    console.log(`   API Base URL: ${this.getApiBaseUrl()}`);
    console.log(`   Mock API Base URL: ${this.getMockApiBaseUrl()}`);
    console.log(`   Mock Images API URL: ${this.getMockImagesApiUrl()}`);
    console.log(`   Static Files URL: ${this.getStaticFilesUrl()}`);
    console.log(`   Firebase Project ID: ${this.firebaseProjectId ? "[SUCCESS] Set" : "[ERROR] Missing"}`);
    console.log(`   Google Credentials: ${this.googleApplicationCredentials ? "[SUCCESS] Set" : "[ERROR] Missing"}`);
    console.log(`   Premier League API Key: ${this.premierLeagueApiKey ? "[SUCCESS] Set" : "[ERROR] Missing"}`);
  }

  getLeagueId() {
    return this.leagueId;
  }
}

// Create singleton instance
const appConfig = new AppConfig();

module.exports = appConfig;
