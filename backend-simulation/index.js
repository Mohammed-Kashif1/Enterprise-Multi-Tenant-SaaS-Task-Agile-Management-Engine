const { Pool } = require('pg');

// Connect using the restricted application role we created
const pool = new Pool({
  user: 'saas_api_user',
  host: 'localhost',
  database: 'saas_tracker',
  password: 'saas_secure_prod_999',
  port: 5432,
});

async function fetchIssuesForTenant(tenantId, userId, companyName) {
  const client = await pool.connect();
  try {
    console.log(`\n--- Simulating API Request for ${companyName} ---`);
    
    // 1. Open Transaction
    await client.query('BEGIN');
    
    // 2. Inject Session Context (Row-Level Security kicks in here)
    await client.query(`SET LOCAL app.current_tenant_id = '${tenantId}'`);
    await client.query(`SET LOCAL app.current_user_id = '${userId}'`);
    
    // 3. Query the database (Notice there is NO "WHERE tenant_id =" clause!)
    const result = await client.query('SELECT issue_key, title FROM core.issues');
    
    console.log(`Found ${result.rowCount} issues:`);
    console.table(result.rows);
    
    // 4. Commit and clear context
    await client.query('COMMIT');
  } catch (error) {
    await client.query('ROLLBACK');
    console.error('Error:', error.message);
  } finally {
    client.release();
  }
}

async function run() {
  // Acme Corp IDs from our seed data
  const acmeTenant = 'a0000000-0000-0000-0000-000000000001';
  const acmeUser = '10000000-0000-0000-0000-000000000002'; // Bob
  
  // Stark Industries IDs from our seed data
  const starkTenant = 'b0000000-0000-0000-0000-000000000001';
  const starkUser = '10000000-0000-0000-0000-000000000003'; // Tony

  await fetchIssuesForTenant(acmeTenant, acmeUser, 'Acme Corp');
  await fetchIssuesForTenant(starkTenant, starkUser, 'Stark Industries');
  
  pool.end();
}

run();