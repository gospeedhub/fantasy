# Backend Architecture

## The Server Side

The backend runs on Firebase Cloud Functions using Node.js. The main HTTP API is an Express application exported as a Firebase HTTPS function. The backend also includes callable functions, scheduled functions, Pub/Sub workers, and Firestore-triggered functions for work that should happen outside normal request-response flows.

The code is organized around routes, services, models, middleware, configuration, and scheduler modules. Routes define the HTTP surface. Services contain business logic and integrations. Models shape domain data. Middleware handles concerns like authentication, authorization, request security, and routing-level access control.

## Service Layer

Services handle specific domains. The ScoringEngineService calculates player match points from player statistics and active scoring rules. The PredictionService manages prediction windows and prediction submissions. The PremierLeagueService reads and syncs football data through Firestore and API-Football. Other services handle registration, referrals, user points, drafting points, reminders, monitoring, telemetry, email summaries, data sync, and background automation.

The service layer keeps domain behavior close to the workflows it supports. This makes scoring, predictions, user points, API sync, notifications, and scheduled processing easier to understand and test in isolation.

## API Design

The Express API uses resource-oriented routes where that shape fits the feature. It also includes operational, admin, mock-data, and workflow endpoints where command-style routes are more practical.

Responses generally use JSON and commonly include success flags, data payloads, messages, or error details depending on the route. Admin routes use a stricter middleware chain, user routes validate Firebase ID tokens, and some public or optional-auth routes are intentionally available for read-only, testing, configuration, or discovery workflows.

Firebase callable functions support authentication, email OTP flows, password reset flows, admin setup, SSO ticket exchange, device tracking, and manual background job initiation.

## Database Integration

Firebase Firestore is the primary data store. Collections represent users, teams, players, fixtures, predictions, points, rankings, referrals, admin users, cron jobs, API usage, and other application domains.

Relationships are typically maintained through stable identifiers such as user IDs, match IDs, team IDs, referral IDs, and season IDs. Some data is nested into subcollections where that structure fits the access pattern, such as season fixtures and referral network data.

Firestore security rules protect client-side access, while privileged server-side writes go through the Firebase Admin SDK. Composite indexes support the query patterns used by rankings, admin views, queues, logs, and prediction workflows.

## External API Integration

The backend integrates with API-Football for Premier League teams, fixtures, standings, player information, player statistics, and match data. The API integration includes request throttling, quota tracking, retry handling, usage logging, and optional local caching.

Fetched football data is normalized into Firestore so the application can serve most reads from the database instead of calling the external API directly on every request.

## Security

Firebase Authentication provides user identity. The backend verifies Firebase ID tokens on protected routes and callable functions. Admin access is checked through custom claims and the `adminUsers` collection, with role and permission middleware for sensitive operations.

The Express app applies security headers, CORS configuration, JSON body limits, request logging, and rate limiting. Feature-specific validation is handled with schema validation or service-level checks where needed. Firestore rules define what authenticated clients can read or write directly, while protected server workflows use the Admin SDK.

## Performance

The backend uses lazy service initialization, local in-memory caching, Firestore-backed sync data, and scheduled processing to reduce repeated work during user requests. API-Football responses can be cached locally when caching is enabled, and quota metadata is cached briefly to avoid unnecessary reads.

Scheduled functions handle recurring tasks such as reminders, data health checks, scoring checks, fixture completion, rankings, summaries, API usage aggregation, live fixture updates, and roster sync. This keeps longer-running maintenance workflows away from normal API traffic.

## Error Handling

Routes and services handle expected validation, authentication, permission, and workflow errors close to where they occur. The Express app also includes fallback handlers for unknown endpoints and unexpected server errors.

Background workers and scheduled jobs log execution status so failures can be inspected without blocking user-facing requests.

## Testing

Jest tests cover important service behavior, scheduler behavior, registration, referrals, prediction availability, user points, team statistics, weekly email data, and execution bridge job mapping. The test suite focuses on domain logic and the background workflows that are most important to keep stable.

## Deployment

The backend deploys through Firebase Functions. Environment-specific configuration lives in the Functions environment and centralized app configuration. The API exposes health and status endpoints, while telemetry, monitoring services, execution logs, and API usage logs support operational visibility.

That's the backend architecture: an Express API backed by Firebase Functions, Firestore, domain services, scheduled automation, and operational tooling.
