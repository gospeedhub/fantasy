const { Pool } = require('pg');
const path = require('path');

class DatabaseService {
  constructor() {
    this.pool = new Pool({
      user: process.env.DB_USER || 'postgres',
      host: process.env.DB_HOST || 'localhost',
      database: process.env.DB_NAME || 'fantasy_league',
      password: process.env.DB_PASSWORD || 'password',
      port: process.env.DB_PORT || 5432,
      ssl: process.env.NODE_ENV === 'production' ? { rejectUnauthorized: false } : false
    });

    this.initializeDatabase();
  }

  /**
   * Initialize database connection and create tables
   */
  async initializeDatabase() {
    try {
      // Test connection
      const client = await this.pool.connect();
      console.log('[SUCCESS] PostgreSQL: Connected to database');
      client.release();

      // Create tables if they don't exist
      await this.createTables();
    } catch (error) {
      console.error('[ERROR] PostgreSQL: Connection failed:', error.message);
      throw error;
    }
  }

  /**
   * Create database tables from schema
   */
  async createTables() {
    try {
      const fs = require('fs').promises;
      const schemaPath = path.join(__dirname, 'schema.sql');
      const schema = await fs.readFile(schemaPath, 'utf8');
      
      await this.pool.query(schema);
      console.log('[SUCCESS] PostgreSQL: Tables created successfully');
    } catch (error) {
      console.error('[ERROR] PostgreSQL: Error creating tables:', error.message);
      throw error;
    }
  }

  /**
   * Insert or update teams data
   */
  async upsertTeams(teams) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      
      for (const team of teams) {
        await client.query(`
          INSERT INTO teams (
            id, name, short_name, full_name, city, stadium, capacity, founded,
            logo_url, primary_color, secondary_color, league_position, points,
            games_played, wins, draws, losses, goals_for, goals_against,
            goal_difference, manager, website
          ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22)
          ON CONFLICT (id) DO UPDATE SET
            name = EXCLUDED.name,
            short_name = EXCLUDED.short_name,
            full_name = EXCLUDED.full_name,
            city = EXCLUDED.city,
            stadium = EXCLUDED.stadium,
            capacity = EXCLUDED.capacity,
            founded = EXCLUDED.founded,
            logo_url = EXCLUDED.logo_url,
            primary_color = EXCLUDED.primary_color,
            secondary_color = EXCLUDED.secondary_color,
            league_position = EXCLUDED.league_position,
            points = EXCLUDED.points,
            games_played = EXCLUDED.games_played,
            wins = EXCLUDED.wins,
            draws = EXCLUDED.draws,
            losses = EXCLUDED.losses,
            goals_for = EXCLUDED.goals_for,
            goals_against = EXCLUDED.goals_against,
            goal_difference = EXCLUDED.goal_difference,
            manager = EXCLUDED.manager,
            website = EXCLUDED.website,
            updated_at = CURRENT_TIMESTAMP
        `, [
          team.id, team.name, team.shortName, team.fullName, team.city,
          team.stadium, team.capacity, team.founded, team.logoUrl,
          team.primaryColor, team.secondaryColor, team.leaguePosition,
          team.points, team.gamesPlayed, team.wins, team.draws, team.losses,
          team.goalsFor, team.goalsAgainst, team.goalDifference,
          team.manager, team.website
        ]);
      }
      
      await client.query('COMMIT');
      console.log(`[SUCCESS] PostgreSQL: Upserted ${teams.length} teams`);
    } catch (error) {
      await client.query('ROLLBACK');
      console.error('[ERROR] PostgreSQL: Error upserting teams:', error.message);
      throw error;
    } finally {
      client.release();
    }
  }

  /**
   * Insert or update players data
   */
  async upsertPlayers(players) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      
      for (const player of players) {
        await client.query(`
          INSERT INTO players (
            id, name, team_id, team_short_name, position, age, nationality,
            overall_rating, market_value, photo_url, points_color, team_name,
            image_url, points
          ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
          ON CONFLICT (id) DO UPDATE SET
            name = EXCLUDED.name,
            team_id = EXCLUDED.team_id,
            team_short_name = EXCLUDED.team_short_name,
            position = EXCLUDED.position,
            age = EXCLUDED.age,
            nationality = EXCLUDED.nationality,
            overall_rating = EXCLUDED.overall_rating,
            market_value = EXCLUDED.market_value,
            photo_url = EXCLUDED.photo_url,
            points_color = EXCLUDED.points_color,
            team_name = EXCLUDED.team_name,
            image_url = EXCLUDED.image_url,
            points = EXCLUDED.points,
            updated_at = CURRENT_TIMESTAMP
        `, [
          player.id, player.name, player.teamId, player.teamShortName,
          player.position, player.age, player.nationality, player.overallRating,
          player.marketValue, player.photoUrl, player.pointsColor,
          player.teamName, player.imageUrl, player.points
        ]);
      }
      
      await client.query('COMMIT');
      console.log(`[SUCCESS] PostgreSQL: Upserted ${players.length} players`);
    } catch (error) {
      await client.query('ROLLBACK');
      console.error('[ERROR] PostgreSQL: Error upserting players:', error.message);
      throw error;
    } finally {
      client.release();
    }
  }

  /**
   * Insert or update player statistics
   */
  async upsertPlayerStatistics(playerStats) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      
      for (const [playerId, stats] of Object.entries(playerStats)) {
        await client.query(`
          INSERT INTO player_statistics (
            player_id, season, appearances, goals, assists, shots_on_target,
            key_passes, clean_sheets, tackles, blocks, interceptions, clearances,
            saves, penalty_saves, goals_against, yellow_cards, red_cards, minutes_played
          ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18)
          ON CONFLICT (player_id, season) DO UPDATE SET
            appearances = EXCLUDED.appearances,
            goals = EXCLUDED.goals,
            assists = EXCLUDED.assists,
            shots_on_target = EXCLUDED.shots_on_target,
            key_passes = EXCLUDED.key_passes,
            clean_sheets = EXCLUDED.clean_sheets,
            tackles = EXCLUDED.tackles,
            blocks = EXCLUDED.blocks,
            interceptions = EXCLUDED.interceptions,
            clearances = EXCLUDED.clearances,
            saves = EXCLUDED.saves,
            penalty_saves = EXCLUDED.penalty_saves,
            goals_against = EXCLUDED.goals_against,
            yellow_cards = EXCLUDED.yellow_cards,
            red_cards = EXCLUDED.red_cards,
            minutes_played = EXCLUDED.minutes_played,
            updated_at = CURRENT_TIMESTAMP
        `, [
          parseInt(playerId), stats.season, stats.appearances, stats.goals,
          stats.assists, stats.shotsOnTarget, stats.keyPasses, stats.cleanSheets,
          stats.tackles, stats.blocks, stats.interceptions, stats.clearances,
          stats.saves, stats.penaltySaves, stats.goalsAgainst, stats.yellowCards,
          stats.redCards, stats.minutesPlayed
        ]);
      }
      
      await client.query('COMMIT');
      console.log(`[SUCCESS] PostgreSQL: Upserted ${Object.keys(playerStats).length} player statistics`);
    } catch (error) {
      await client.query('ROLLBACK');
      console.error('[ERROR] PostgreSQL: Error upserting player statistics:', error.message);
      throw error;
    } finally {
      client.release();
    }
  }

  /**
   * Insert or update league standings
   */
  async upsertLeagueStandings(standings, season = '2024/25') {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      
      for (const standing of standings) {
        await client.query(`
          INSERT INTO league_standings (
            team_id, season, position, points, games_played, wins, draws, losses,
            goals_for, goals_against, goal_difference
          ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
          ON CONFLICT (team_id, season) DO UPDATE SET
            position = EXCLUDED.position,
            points = EXCLUDED.points,
            games_played = EXCLUDED.games_played,
            wins = EXCLUDED.wins,
            draws = EXCLUDED.draws,
            losses = EXCLUDED.losses,
            goals_for = EXCLUDED.goals_for,
            goals_against = EXCLUDED.goals_against,
            goal_difference = EXCLUDED.goal_difference,
            updated_at = CURRENT_TIMESTAMP
        `, [
          standing.teamId, season, standing.position, standing.points,
          standing.gamesPlayed, standing.wins, standing.draws, standing.losses,
          standing.goalsFor, standing.goalsAgainst, standing.goalDifference
        ]);
      }
      
      await client.query('COMMIT');
      console.log(`[SUCCESS] PostgreSQL: Upserted ${standings.length} league standings`);
    } catch (error) {
      await client.query('ROLLBACK');
      console.error('[ERROR] PostgreSQL: Error upserting league standings:', error.message);
      throw error;
    } finally {
      client.release();
    }
  }

  /**
   * Insert or update fixtures
   */
  async upsertFixtures(fixtures, season = '2024/25') {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      
      for (const fixture of fixtures) {
        await client.query(`
          INSERT INTO fixtures (
            id, home_team_id, away_team_id, home_team_name, away_team_name,
            home_team_score, away_team_score, match_date, status, venue, referee, season
          ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
          ON CONFLICT (id) DO UPDATE SET
            home_team_id = EXCLUDED.home_team_id,
            away_team_id = EXCLUDED.away_team_id,
            home_team_name = EXCLUDED.home_team_name,
            away_team_name = EXCLUDED.away_team_name,
            home_team_score = EXCLUDED.home_team_score,
            away_team_score = EXCLUDED.away_team_score,
            match_date = EXCLUDED.match_date,
            status = EXCLUDED.status,
            venue = EXCLUDED.venue,
            referee = EXCLUDED.referee,
            season = EXCLUDED.season,
            updated_at = CURRENT_TIMESTAMP
        `, [
          fixture.id, fixture.homeTeamId, fixture.awayTeamId, fixture.homeTeamName,
          fixture.awayTeamName, fixture.homeTeamScore, fixture.awayTeamScore,
          fixture.date, fixture.status, fixture.venue, fixture.referee, season
        ]);
      }
      
      await client.query('COMMIT');
      console.log(`[SUCCESS] PostgreSQL: Upserted ${fixtures.length} fixtures`);
    } catch (error) {
      await client.query('ROLLBACK');
      console.error('[ERROR] PostgreSQL: Error upserting fixtures:', error.message);
      throw error;
    } finally {
      client.release();
    }
  }

  /**
   * Get teams from database
   */
  async getTeams() {
    try {
      const result = await this.pool.query(`
        SELECT t.*, ls.position as league_position, ls.points, ls.games_played,
               ls.wins, ls.draws, ls.losses, ls.goals_for, ls.goals_against,
               ls.goal_difference
        FROM teams t
        LEFT JOIN league_standings ls ON t.id = ls.team_id AND ls.season = '2024/25'
        ORDER BY ls.position ASC NULLS LAST
      `);
      
      return result.rows.map(row => ({
        id: row.id,
        name: row.name,
        shortName: row.short_name,
        fullName: row.full_name,
        city: row.city,
        stadium: row.stadium,
        capacity: row.capacity,
        founded: row.founded,
        logoUrl: row.logo_url,
        primaryColor: row.primary_color,
        secondaryColor: row.secondary_color,
        leaguePosition: row.league_position || 0,
        points: row.points || 0,
        gamesPlayed: row.games_played || 0,
        wins: row.wins || 0,
        draws: row.draws || 0,
        losses: row.losses || 0,
        goalsFor: row.goals_for || 0,
        goalsAgainst: row.goals_against || 0,
        goalDifference: row.goal_difference || 0,
        manager: row.manager,
        website: row.website
      }));
    } catch (error) {
      console.error('[ERROR] PostgreSQL: Error getting teams:', error.message);
      throw error;
    }
  }

  /**
   * Get players from database
   */
  async getPlayers(filters = {}) {
    try {
      let query = `
        SELECT p.*, t.name as team_name, t.short_name as team_short_name
        FROM players p
        LEFT JOIN teams t ON p.team_id = t.id
        WHERE 1=1
      `;
      const params = [];
      let paramCount = 0;

      if (filters.teamId) {
        paramCount++;
        query += ` AND p.team_id = $${paramCount}`;
        params.push(parseInt(filters.teamId));
      }

      if (filters.position) {
        paramCount++;
        query += ` AND p.position = $${paramCount}`;
        params.push(filters.position.toUpperCase());
      }

      if (filters.q) {
        paramCount++;
        query += ` AND LOWER(p.name) LIKE $${paramCount}`;
        params.push(`%${filters.q.toLowerCase()}%`);
      }

      query += ' ORDER BY p.name ASC';

      const result = await this.pool.query(query, params);
      
      return result.rows.map(row => ({
        id: row.id,
        name: row.name,
        teamId: row.team_id,
        teamShortName: row.team_short_name,
        position: row.position,
        age: row.age,
        nationality: row.nationality,
        overallRating: row.overall_rating,
        marketValue: row.market_value,
        photoUrl: row.photo_url,
        pointsColor: row.points_color,
        teamName: row.team_name,
        imageUrl: row.image_url,
        points: row.points
      }));
    } catch (error) {
      console.error('[ERROR] PostgreSQL: Error getting players:', error.message);
      throw error;
    }
  }

  /**
   * Get player statistics from database
   */
  async getPlayerStatistics(playerId = null) {
    try {
      let query = `
        SELECT ps.*, p.name as player_name
        FROM player_statistics ps
        LEFT JOIN players p ON ps.player_id = p.id
        WHERE ps.season = '2024/25'
      `;
      const params = [];

      if (playerId) {
        query += ' AND ps.player_id = $1';
        params.push(parseInt(playerId));
      }

      const result = await this.pool.query(query, params);
      
      if (playerId) {
        const row = result.rows[0];
        if (!row) return null;
        
        return {
          season: row.season,
          appearances: row.appearances,
          goals: row.goals,
          assists: row.assists,
          shotsOnTarget: row.shots_on_target,
          keyPasses: row.key_passes,
          cleanSheets: row.clean_sheets,
          tackles: row.tackles,
          blocks: row.blocks,
          interceptions: row.interceptions,
          clearances: row.clearances,
          saves: row.saves,
          penaltySaves: row.penalty_saves,
          goalsAgainst: row.goals_against,
          yellowCards: row.yellow_cards,
          redCards: row.red_cards,
          minutesPlayed: row.minutes_played
        };
      }

      // Return all player statistics
      const stats = {};
      result.rows.forEach(row => {
        stats[row.player_id] = {
          season: row.season,
          appearances: row.appearances,
          goals: row.goals,
          assists: row.assists,
          shotsOnTarget: row.shots_on_target,
          keyPasses: row.key_passes,
          cleanSheets: row.clean_sheets,
          tackles: row.tackles,
          blocks: row.blocks,
          interceptions: row.interceptions,
          clearances: row.clearances,
          saves: row.saves,
          penaltySaves: row.penalty_saves,
          goalsAgainst: row.goals_against,
          yellowCards: row.yellow_cards,
          redCards: row.red_cards,
          minutesPlayed: row.minutes_played
        };
      });

      return stats;
    } catch (error) {
      console.error('[ERROR] PostgreSQL: Error getting player statistics:', error.message);
      throw error;
    }
  }

  /**
   * Log API usage
   */
  async logApiUsage(endpoint, success = true, errorMessage = null) {
    try {
      await this.pool.query(`
        INSERT INTO api_usage_log (endpoint, success, error_message, date)
        VALUES ($1, $2, $3, CURRENT_DATE)
      `, [endpoint, success, errorMessage]);
    } catch (error) {
      console.error('[ERROR] PostgreSQL: Error logging API usage:', error.message);
    }
  }

  /**
   * Update data sync status
   */
  async updateSyncStatus(dataType, status, recordsSynced = 0, errorMessage = null) {
    try {
      await this.pool.query(`
        INSERT INTO data_sync_status (data_type, sync_status, records_synced, error_message, last_sync)
        VALUES ($1, $2, $3, $4, CURRENT_TIMESTAMP)
        ON CONFLICT (data_type) DO UPDATE SET
          sync_status = EXCLUDED.sync_status,
          records_synced = EXCLUDED.records_synced,
          error_message = EXCLUDED.error_message,
          last_sync = EXCLUDED.last_sync,
          updated_at = CURRENT_TIMESTAMP
      `, [dataType, status, recordsSynced, errorMessage]);
    } catch (error) {
      console.error('[ERROR] PostgreSQL: Error updating sync status:', error.message);
    }
  }

  /**
   * Get data sync status
   */
  async getSyncStatus() {
    try {
      const result = await this.pool.query(`
        SELECT * FROM data_sync_status
        ORDER BY last_sync DESC
      `);
      return result.rows;
    } catch (error) {
      console.error('[ERROR] PostgreSQL: Error getting sync status:', error.message);
      return [];
    }
  }

  /**
   * Close database connection
   */
  async close() {
    await this.pool.end();
    console.log('[SUCCESS] PostgreSQL: Connection closed');
  }
}

module.exports = DatabaseService;
